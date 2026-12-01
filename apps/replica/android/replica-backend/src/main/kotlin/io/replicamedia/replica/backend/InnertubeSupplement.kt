package io.replicamedia.replica.backend

import kmphttp.KmpHttpClient
import kmphttp.MediaTypeX.toMediaTypeOrNull
import kmphttp.RequestBody
import kmphttp.RequestBuilder
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import java.net.URLDecoder
import java.security.MessageDigest

class InnertubeSupplement(
    private val httpClient: KmpHttpClient,
    private val cookieProvider: () -> String,
) {
    private val json = Json { ignoreUnknownKeys = true }

    private fun extractCookie(cookieHeader: String, name: String): String? {
        return cookieHeader.split(';')
            .map { it.trim() }
            .firstOrNull { it.startsWith("$name=") }
            ?.substringAfter('=')
            ?.trim()
            ?.takeIf { it.isNotEmpty() }
    }

    private fun buildSapisidHash(cookieHeader: String): String? {
        val sapisid = extractCookie(cookieHeader, "SAPISID")
            ?: extractCookie(cookieHeader, "__Secure-3PAPISID")
            ?: return null
        val ts = System.currentTimeMillis() / 1000L
        val payload = "$ts $sapisid https://www.youtube.com"
        val digest = MessageDigest.getInstance("SHA-1")
            .digest(payload.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
        return "SAPISIDHASH ${ts}_$digest"
    }

    private suspend fun postInnertube(
        endpoint: String,
        bodyFields: Map<String, kotlinx.serialization.json.JsonElement>,
        auth: JsonObject?,
    ): JsonObject {
        val cookieHeader = auth?.get("cookie")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
            ?: cookieProvider()
        val clientVersion = auth?.get("client_version")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
            ?: "2.20250201.00.00"
        val visitorData = auth?.get("visitor_data")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
        val authUser = auth?.get("auth_user")?.jsonPrimitive?.content?.toIntOrNull() ?: 0
        val delegated = auth?.get("delegated_session_id")?.jsonPrimitive?.content
            ?.takeIf { it.isNotBlank() && it != "null" }

        val payload = buildJsonObject {
            put("context", buildJsonObject {
                put("client", buildJsonObject {
                    put("clientName", "WEB")
                    put("clientVersion", clientVersion)
                    put("hl", "ko")
                    put("gl", "KR")
                    if (visitorData != null) put("visitorData", visitorData)
                })
                if (delegated != null) {
                    put("user", buildJsonObject { put("onBehalfOfUser", delegated) })
                }
            })
            for ((k, v) in bodyFields) {
                put(k, v)
            }
        }

        val reqBuilder = RequestBuilder()
            .url("https://www.youtube.com/youtubei/v1/$endpoint?prettyPrint=false")
            .post(RequestBody.create("application/json; charset=utf-8".toMediaTypeOrNull(), payload.toString()))
            .header("Origin", "https://www.youtube.com")
            .header("Referer", "https://www.youtube.com/")
            .header("X-Origin", "https://www.youtube.com")
            .header("X-Youtube-Client-Name", "1")
            .header("X-Youtube-Client-Version", clientVersion)
            .header("X-Goog-AuthUser", authUser.toString())
            .header("User-Agent", DESKTOP_UA)
        if (cookieHeader.isNotBlank()) {
            reqBuilder.header("Cookie", cookieHeader)
            buildSapisidHash(cookieHeader)?.let { reqBuilder.header("Authorization", it) }
        }
        if (visitorData != null) {
            reqBuilder.header("X-Goog-Visitor-Id", visitorData)
        }
        if (delegated != null) {
            reqBuilder.header("X-Goog-PageId", delegated)
        }

        val response = httpClient.execute(reqBuilder.build())
        val text = response.body.string()
        if (response.code !in 200..299) {
            throw IllegalStateException("YouTube API 오류 (${response.code})")
        }
        val result = json.parseToJsonElement(text).jsonObject
        val status = result["status"]?.jsonPrimitive?.content
        check(status == null || status == "STATUS_SUCCEEDED") { "YouTube API 오류 ($status)" }
        return result
    }

    suspend fun createEmptyPlaylist(
        title: String,
        description: String?,
        auth: JsonObject?,
    ): String {
        val fields = mutableMapOf<String, kotlinx.serialization.json.JsonElement>(
            "title" to JsonPrimitive(title),
            "privacyStatus" to JsonPrimitive("PRIVATE"),
        )
        if (!description.isNullOrBlank()) {
            fields["description"] = JsonPrimitive(description)
        }
        val root = postInnertube("playlist/create", fields, auth)
        return root["playlistId"]?.jsonPrimitive?.content
            ?: throw IllegalStateException("생성된 재생목록 ID를 받지 못했습니다.")
    }

    suspend fun renamePlaylist(
        playlistId: String,
        newTitle: String,
        auth: JsonObject?,
    ) {
        val actions = buildJsonArray {
            add(buildJsonObject {
                put("action", "ACTION_SET_PLAYLIST_NAME")
                put("playlistName", newTitle)
            })
        }
        postInnertube(
            "browse/edit_playlist",
            mapOf("playlistId" to JsonPrimitive(playlistId), "actions" to actions),
            auth,
        )
    }

    suspend fun deletePlaylist(playlistId: String, auth: JsonObject?) {
        postInnertube(
            "playlist/delete",
            mapOf("playlistId" to JsonPrimitive(playlistId)),
            auth,
        )
    }

    suspend fun editPlaylistActions(
        playlistId: String,
        actions: JsonArray,
        auth: JsonObject?,
    ) {
        if (actions.isEmpty()) return
        postInnertube(
            "browse/edit_playlist",
            mapOf("playlistId" to JsonPrimitive(playlistId), "actions" to actions),
            auth,
        )
    }

    suspend fun fetchChannelExtra(
        channelId: String,
        auth: JsonObject?,
    ): JsonObject {
        val root = postInnertube(
            "browse",
            mapOf("browseId" to JsonPrimitive(channelId)),
            auth,
        )
        val headerVm = findFirstObject(root, "pageHeaderViewModel")
        val description = headerVm
            ?.get("description")?.asObj()
            ?.get("descriptionPreviewViewModel")?.asObj()
            ?.get("description")?.asObj()
            ?.get("content")?.asStr()
            ?: findFirstObject(root, "channelMetadataRenderer")?.get("description")?.asStr()
        val linksSummary = headerVm
            ?.get("attribution")?.asObj()
            ?.get("attributionViewModel")?.asObj()
            ?.get("text")?.asObj()
            ?.get("content")?.asStr()
        val aboutToken = headerVm?.let { findContinuationToken(it) }

        var postsTitle: String? = null
        var postsParams: String? = null
        val tabs = root["contents"]?.asObj()
            ?.get("twoColumnBrowseResultsRenderer")?.asObj()
            ?.get("tabs")?.asArr()
            .orEmpty()
        for (tabEl in tabs) {
            val tr = tabEl.asObj()?.get("tabRenderer")?.asObj() ?: continue
            val title = tr["title"]?.asStr().orEmpty()
            val ep = tr["endpoint"]?.asObj()
            val webUrl = ep?.get("commandMetadata")?.asObj()
                ?.get("webCommandMetadata")?.asObj()
                ?.get("url")?.asStr().orEmpty()
            if (webUrl.endsWith("/posts") ||
                webUrl.endsWith("/community") ||
                title == "게시물" ||
                title.equals("Posts", ignoreCase = true) ||
                title.equals("Community", ignoreCase = true)
            ) {
                postsTitle = title.ifBlank { "게시물" }
                postsParams = ep?.get("browseEndpoint")?.asObj()?.get("params")?.asStr()
                break
            }
        }

        return buildJsonObject {
            description?.takeIf { it.isNotBlank() }?.let { put("description", it) }
            linksSummary?.takeIf { it.isNotBlank() }?.let { put("links_summary", it) }
            aboutToken?.takeIf { it.isNotBlank() }?.let { put("about_token", it) }
            postsTitle?.let { put("posts_title", it) }
            postsParams?.let { put("posts_params", it) }
        }
    }

    suspend fun fetchChannelAbout(
        channelId: String,
        aboutToken: String?,
        auth: JsonObject?,
    ): JsonObject {
        val fields = if (!aboutToken.isNullOrBlank()) {
            mapOf("continuation" to JsonPrimitive(aboutToken))
        } else {
            mapOf(
                "browseId" to JsonPrimitive(channelId),
                "params" to JsonPrimitive("EgVhYm91dPIGBAoCEgA%3D"),
            )
        }
        val root = postInnertube("browse", fields, auth)
        val aboutVm = findFirstObject(root, "aboutChannelViewModel")
        val legacyAbout = findFirstObject(root, "channelAboutFullMetadataRenderer")
        val description = aboutVm?.get("description")?.asStr()
            ?: legacyAbout?.get("description")?.asObj()?.get("simpleText")?.asStr()
            ?: ""
        val links = buildJsonArray {
            val linkModels = aboutVm?.get("links")?.asArr().orEmpty()
            for (el in linkModels) {
                val vm = el.asObj()?.get("channelExternalLinkViewModel")?.asObj() ?: continue
                val title = vm["title"]?.asObj()?.get("content")?.asStr().orEmpty()
                val linkObj = vm["link"]?.asObj()
                val displayUrl = linkObj?.get("content")?.asStr().orEmpty()
                val rawUrl = linkObj?.get("commandRuns")?.asArr()
                    ?.firstOrNull()?.asObj()
                    ?.get("onTap")?.asObj()
                    ?.get("innertubeCommand")?.asObj()
                    ?.get("urlEndpoint")?.asObj()
                    ?.get("url")?.asStr()
                    ?: displayUrl
                val resolvedUrl = unwrapYoutubeRedirect(rawUrl)
                if (resolvedUrl.isNotBlank()) {
                    add(buildJsonObject {
                        put("title", title.ifBlank { displayUrl.ifBlank { resolvedUrl } })
                        put("display_url", displayUrl.ifBlank { resolvedUrl })
                        put("url", resolvedUrl)
                    })
                }
            }
        }
        return buildJsonObject {
            put("description", description)
            put("links", links)
            aboutVm?.get("joinedDateText")?.asObj()?.get("content")?.asStr()?.let { put("joined", it) }
            aboutVm?.get("viewCountText")?.asStr()?.let { put("views", it) }
            aboutVm?.get("country")?.asStr()?.let { put("country", it) }
        }
    }

    suspend fun fetchChannelPosts(
        channelId: String,
        params: String?,
        continuation: String?,
        auth: JsonObject?,
    ): JsonObject {
        val fields = if (!continuation.isNullOrBlank()) {
            mapOf("continuation" to JsonPrimitive(continuation))
        } else {
            mapOf(
                "browseId" to JsonPrimitive(channelId),
                "params" to JsonPrimitive(params?.takeIf { it.isNotBlank() } ?: "EgVwb3N0c_IGBAoCEgA%3D"),
            )
        }
        val root = postInnertube("browse", fields, auth)
        val rawPosts = mutableListOf<JsonObject>()
        collectObjectsByKey(root, "backstagePostRenderer", rawPosts)
        val seen = mutableSetOf<String>()
        val posts = buildJsonArray {
            for (p in rawPosts) {
                val id = p["postId"]?.asStr().orEmpty()
                if (id.isBlank() || !seen.add(id)) continue
                val author = readText(p["authorText"])
                val avatar = p["authorThumbnail"]?.asObj()?.get("thumbnails")?.asArr()
                    ?.lastOrNull()?.asObj()?.get("url")?.asStr().orEmpty()
                val published = readText(p["publishedTimeText"])
                val text = readText(p["contentText"])
                val likes = readText(p["voteCount"])
                val comments = p["actionButtons"]?.asObj()
                    ?.get("commentActionButtonsRenderer")?.asObj()
                    ?.get("replyButton")?.asObj()
                    ?.get("buttonRenderer")?.asObj()
                    ?.get("text")?.let { readText(it) }
                    .orEmpty()
                val images = buildJsonArray {
                    val att = p["backstageAttachment"]?.asObj()
                    val singleImg = att?.get("backstageImageRenderer")?.asObj()
                        ?.get("image")?.asObj()?.get("thumbnails")?.asArr()
                        ?.lastOrNull()?.asObj()?.get("url")?.asStr()
                    if (!singleImg.isNullOrBlank()) add(JsonPrimitive(normalizeThumbUrl(singleImg)))
                    val multi = att?.get("postMultiImageRenderer")?.asObj()?.get("images")?.asArr().orEmpty()
                    for (imgEl in multi) {
                        val u = imgEl.asObj()?.get("backstageImageRenderer")?.asObj()
                            ?.get("image")?.asObj()?.get("thumbnails")?.asArr()
                            ?.lastOrNull()?.asObj()?.get("url")?.asStr()
                        if (!u.isNullOrBlank()) add(JsonPrimitive(normalizeThumbUrl(u)))
                    }
                }
                add(buildJsonObject {
                    put("id", id)
                    put("author", author)
                    put("avatar", normalizeThumbUrl(avatar))
                    put("published", published)
                    put("text", text)
                    put("likes", likes)
                    put("comments_count", comments)
                    put("images", images)
                })
            }
        }
        val nextCont = findContinuationToken(root)
        return buildJsonObject {
            put("posts", posts)
            nextCont?.takeIf { it.isNotBlank() }?.let { put("continuation", it) }
        }
    }

    private fun JsonElement?.asObj(): JsonObject? = this as? JsonObject
    private fun JsonElement?.asArr(): JsonArray? = this as? JsonArray
    private fun JsonElement?.asStr(): String? = (this as? JsonPrimitive)?.takeIf { it.isString }?.content

    private fun readText(el: JsonElement?): String {
        val obj = el.asObj() ?: return ""
        obj["simpleText"]?.asStr()?.let { return it }
        obj["content"]?.asStr()?.let { return it }
        val runs = obj["runs"]?.asArr() ?: return ""
        return runs.mapNotNull { it.asObj()?.get("text")?.asStr() }.joinToString("")
    }

    private fun normalizeThumbUrl(url: String): String =
        if (url.startsWith("//")) "https:$url" else url

    private fun unwrapYoutubeRedirect(raw: String): String {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return ""
        if (trimmed.startsWith("https://www.youtube.com/redirect?") || trimmed.startsWith("/redirect?")) {
            val query = trimmed.substringAfter('?', "")
            for (part in query.split('&')) {
                val kv = part.split('=', limit = 2)
                if (kv.size == 2 && kv[0] == "q") {
                    return runCatching { URLDecoder.decode(kv[1], "UTF-8") }.getOrDefault(kv[1])
                }
            }
        }
        return if (trimmed.startsWith("http://") || trimmed.startsWith("https://")) trimmed else "https://$trimmed"
    }

    private fun findFirstObject(el: JsonElement, key: String): JsonObject? {
        when (el) {
            is JsonObject -> {
                el[key]?.asObj()?.let { return it }
                for (v in el.values) {
                    findFirstObject(v, key)?.let { return it }
                }
            }
            is JsonArray -> {
                for (v in el) {
                    findFirstObject(v, key)?.let { return it }
                }
            }
            else -> {}
        }
        return null
    }

    private fun collectObjectsByKey(el: JsonElement, key: String, out: MutableList<JsonObject>) {
        when (el) {
            is JsonObject -> {
                el[key]?.asObj()?.let { out.add(it) }
                for (v in el.values) collectObjectsByKey(v, key, out)
            }
            is JsonArray -> {
                for (v in el) collectObjectsByKey(v, key, out)
            }
            else -> {}
        }
    }

    private fun findContinuationToken(el: JsonElement): String? {
        val item = findFirstObject(el, "continuationItemRenderer") ?: return null
        return item["continuationEndpoint"]?.asObj()
            ?.get("continuationCommand")?.asObj()
            ?.get("token")?.asStr()
    }

    companion object {
        const val DESKTOP_UA =
            "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36"
    }
}
