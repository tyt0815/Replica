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
import java.net.URLEncoder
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
        glOverride: String? = null,
        bypassVisitorData: Boolean = false,
    ): JsonObject {
        val useAuth = glOverride.isNullOrBlank()
        val cookieHeader = if (useAuth) {
            auth?.get("cookie")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
                ?: cookieProvider()
        } else {
            ""
        }
        val clientVersion = auth?.get("client_version")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
            ?: "2.20250201.00.00"
        val visitorData = if (useAuth && !bypassVisitorData) {
            auth?.get("visitor_data")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
        } else {
            null
        }
        val authUser = auth?.get("auth_user")?.jsonPrimitive?.content?.toIntOrNull() ?: 0
        val delegated = if (useAuth) {
            auth?.get("delegated_session_id")?.jsonPrimitive?.content
                ?.takeIf { it.isNotBlank() && it != "null" }
        } else {
            null
        }
        val gl = glOverride?.trim()?.uppercase()?.takeIf { it.length == 2 } ?: "KR"

        val payload = buildJsonObject {
            put("context", buildJsonObject {
                put("client", buildJsonObject {
                    put("clientName", "WEB")
                    put("clientVersion", clientVersion)
                    put("hl", "ko")
                    put("gl", gl)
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
        if (bypassVisitorData) {
            reqBuilder.header("Cache-Control", "no-cache")
            reqBuilder.header("Pragma", "no-cache")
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

    suspend fun fetchHomeFeed(
        continuation: String?,
        auth: JsonObject?,
        refresh: Boolean = false,
    ): JsonObject {
        if (refresh && continuation.isNullOrBlank()) {
            val scraped = runCatching { fetchHomePageInitialData(auth) }.getOrNull()
            if (scraped != null) {
                val parsed = parseHomeFeedRoot(scraped)
                val tracks = parsed["tracks"]?.asArr()
                if (tracks != null && tracks.isNotEmpty()) {
                    return parsed
                }
            }
        }
        val fields = if (!continuation.isNullOrBlank()) {
            mapOf("continuation" to JsonPrimitive(continuation))
        } else {
            mapOf("browseId" to JsonPrimitive("FEwhat_to_watch"))
        }
        val root = postInnertube(
            endpoint = "browse",
            bodyFields = fields,
            auth = auth,
            bypassVisitorData = refresh && continuation.isNullOrBlank(),
        )
        return parseHomeFeedRoot(root)
    }

    private suspend fun fetchHomePageInitialData(auth: JsonObject?): JsonObject? {
        val cookieHeader = auth?.get("cookie")?.jsonPrimitive?.content?.takeIf { it.isNotBlank() }
            ?: cookieProvider()
        val reqBuilder = RequestBuilder()
            .url("https://www.youtube.com/?hl=ko&gl=KR")
            .get()
            .header("User-Agent", DESKTOP_UA)
            .header("Accept-Language", "ko-KR,ko;q=0.9,en-US;q=0.8,en;q=0.7")
            .header("Cache-Control", "no-cache")
            .header("Pragma", "no-cache")
        if (cookieHeader.isNotBlank()) {
            reqBuilder.header("Cookie", cookieHeader)
        }
        val response = httpClient.execute(reqBuilder.build())
        if (response.code !in 200..299) return null
        val html = response.body.string()
        val rawJson = extractAssignedJsonObject(html, "ytInitialData") ?: return null
        return json.parseToJsonElement(rawJson).asObj()
    }

    internal fun extractAssignedJsonObject(html: String, variableName: String): String? {
        val markers = listOf(
            "var $variableName = ",
            "window[\"$variableName\"] = ",
            "$variableName = ",
        )
        var start = -1
        for (marker in markers) {
            val idx = html.indexOf(marker)
            if (idx >= 0) {
                val brace = html.indexOf('{', idx + marker.length)
                if (brace >= 0 && brace - (idx + marker.length) <= 8) {
                    start = brace
                    break
                }
            }
        }
        if (start < 0) return null
        var depth = 0
        var inString = false
        var escaped = false
        for (i in start until html.length) {
            val ch = html[i]
            if (inString) {
                if (escaped) {
                    escaped = false
                } else if (ch == '\\') {
                    escaped = true
                } else if (ch == '"') {
                    inString = false
                }
                continue
            }
            when (ch) {
                '"' -> inString = true
                '{' -> depth++
                '}' -> {
                    depth--
                    if (depth == 0) {
                        return html.substring(start, i + 1)
                    }
                }
            }
        }
        return null
    }

    internal fun parseHomeFeedRoot(root: JsonObject): JsonObject {
        val contents = extractHomeContents(root)
        val seenVideoIds = mutableSetOf<String>()
        val tracks = mutableListOf<JsonObject>()
        val shortsShelves = mutableListOf<JsonObject>()
        var nextCont: String? = null

        for (entry in contents) {
            val obj = entry.asObj() ?: continue
            val contToken = obj["continuationItemRenderer"]?.asObj()
                ?.get("continuationEndpoint")?.asObj()
                ?.get("continuationCommand")?.asObj()
                ?.get("token")?.asStr()
            if (!contToken.isNullOrBlank()) {
                nextCont = contToken
                continue
            }
            val richSection = obj["richSectionRenderer"]?.asObj()
            if (richSection != null) {
                parseShortsShelf(richSection, tracks.size)?.let { shortsShelves.add(it) }
                continue
            }
            val reelShelf = obj["reelShelfRenderer"]?.asObj()
            if (reelShelf != null) {
                parseShortsShelf(reelShelf, tracks.size)?.let { shortsShelves.add(it) }
                continue
            }
            val itemContent = obj["richItemRenderer"]?.asObj()?.get("content")?.asObj() ?: obj
            val parsed = parseHomeVideoItem(itemContent) ?: continue
            val videoId = parsed["video_id"]?.asStr().orEmpty()
            if (videoId.isBlank() || !seenVideoIds.add(videoId)) continue
            tracks.add(parsed)
        }

        if (nextCont.isNullOrBlank()) {
            nextCont = findContinuationToken(root)
        }
        return buildJsonObject {
            put("tracks", JsonArray(tracks))
            if (shortsShelves.isNotEmpty()) {
                put("shorts_shelves", JsonArray(shortsShelves))
            }
            nextCont?.takeIf { it.isNotBlank() }?.let { put("continuation", it) }
        }
    }

    suspend fun sendFeedback(
        feedbackToken: String,
        auth: JsonObject?,
    ) {
        postInnertube(
            "feedback",
            mapOf("feedbackTokens" to buildJsonArray { add(JsonPrimitive(feedbackToken)) }),
            auth,
        )
    }

    suspend fun fetchVideoStoryboard(
        videoId: String,
        auth: JsonObject?,
    ): String? {
        val root = postInnertube(
            "player",
            mapOf("videoId" to JsonPrimitive(videoId)),
            auth,
        )
        val storyboards = root["storyboards"]?.asObj() ?: return null
        return storyboards["playerStoryboardSpecRenderer"]?.asObj()?.get("spec")?.asStr()
            ?: storyboards["playerLiveStoryboardSpecRenderer"]?.asObj()?.get("spec")?.asStr()
    }

    suspend fun fetchMusicHub(gl: String): JsonObject {
        val root = postInnertube(
            "browse",
            mapOf("browseId" to JsonPrimitive("UC-9-kyTW8ZkZNDHQJ6FgpwQ")),
            auth = null,
            glOverride = gl,
        )
        return parseMusicHubResponse(root)
    }

    internal fun parseMusicHubResponse(root: JsonObject): JsonObject {
        val rawSections = mutableListOf<JsonElement>()
        val richGrid = findFirstObject(root, "richGridRenderer")
        val richContents = richGrid?.get("contents")?.asArr().orEmpty()
        if (richContents.isNotEmpty()) {
            rawSections.addAll(richContents)
        }
        val sectionList = findFirstObject(root, "sectionListRenderer")
        val sectionContents = sectionList?.get("contents")?.asArr().orEmpty()
        if (sectionContents.isNotEmpty()) {
            rawSections.addAll(sectionContents)
        }
        val sections = mutableListOf<JsonObject>()
        for (entry in rawSections) {
            val sectionObj = entry.asObj() ?: continue
            val shelf = findFirstObject(sectionObj, "richShelfRenderer")
                ?: findFirstObject(sectionObj, "shelfRenderer")
                ?: sectionObj["itemSectionRenderer"]?.asObj()
                ?: continue
            val title = readText(shelf["title"])
                .ifBlank {
                    readText(
                        findFirstObject(sectionObj, "carouselHeaderRenderer")?.get("title")
                            ?: findFirstObject(sectionObj, "shelfHeaderViewModel")?.get("title"),
                    )
                }
            val items = mutableListOf<JsonObject>()
            val seenIds = mutableSetOf<String>()
            collectMusicHubItems(shelf, items, seenIds)
            if (items.isEmpty()) continue
            sections.add(buildJsonObject {
                put("title", title)
                put("items", JsonArray(items))
            })
        }
        return buildJsonObject {
            put("sections", JsonArray(sections))
        }
    }

    private fun collectMusicHubItems(
        el: JsonElement,
        out: MutableList<JsonObject>,
        seenIds: MutableSet<String>,
    ) {
        when (el) {
            is JsonObject -> {
                for (key in listOf("videoRenderer", "gridVideoRenderer", "compactVideoRenderer")) {
                    el[key]?.asObj()?.let { v ->
                        parseVideoRenderer(v)?.let { parsed ->
                            val id = parsed["video_id"]?.asStr().orEmpty()
                            if (id.isNotBlank() && seenIds.add("v:$id")) {
                                out.add(buildJsonObject {
                                    put("kind", "video")
                                    for ((k, value) in parsed) put(k, value)
                                })
                            }
                        }
                        return
                    }
                }
                for (key in listOf("playlistRenderer", "gridPlaylistRenderer", "compactPlaylistRenderer")) {
                    el[key]?.asObj()?.let { p ->
                        parsePlaylistRenderer(p)?.let { parsed ->
                            val id = parsed["id"]?.asStr().orEmpty()
                            if (id.isNotBlank() && seenIds.add("p:$id")) {
                                out.add(parsed)
                            }
                        }
                        return
                    }
                }
                el["lockupViewModel"]?.asObj()?.let { lv ->
                    val contentType = lv["contentType"]?.asStr().orEmpty()
                    if (contentType == "LOCKUP_CONTENT_TYPE_PLAYLIST" ||
                        contentType == "LOCKUP_CONTENT_TYPE_ALBUM" ||
                        contentType == "LOCKUP_CONTENT_TYPE_STATION"
                    ) {
                        parsePlaylistLockupViewModel(lv)?.let { parsed ->
                            val id = parsed["id"]?.asStr().orEmpty()
                            if (id.isNotBlank() && seenIds.add("p:$id")) {
                                out.add(parsed)
                            }
                        }
                    } else {
                        parseLockupViewModel(lv)?.let { parsed ->
                            val id = parsed["video_id"]?.asStr().orEmpty()
                            if (id.isNotBlank() && seenIds.add("v:$id")) {
                                out.add(buildJsonObject {
                                    put("kind", "video")
                                    for ((k, value) in parsed) put(k, value)
                                })
                            }
                        }
                    }
                    return
                }
                for (v in el.values) collectMusicHubItems(v, out, seenIds)
            }
            is JsonArray -> {
                for (v in el) collectMusicHubItems(v, out, seenIds)
            }
            else -> {}
        }
    }

    private fun parsePlaylistRenderer(p: JsonObject): JsonObject? {
        val id = p["playlistId"]?.asStr().orEmpty()
        val title = readText(p["title"])
        if (id.isBlank() || title.isBlank()) return null
        val thumb = extractBestThumbUrl(
            p["thumbnail"]?.asObj()?.get("thumbnails")
                ?: p["thumbnails"]?.asArr()?.firstOrNull()?.asObj()?.get("thumbnails"),
        )
        val subtitle = readText(p["shortBylineText"] ?: p["longBylineText"])
        val itemCount = readText(p["videoCountText"] ?: p["videoCountShortText"])
            .ifBlank { p["videoCount"]?.asStr().orEmpty() }
        return buildJsonObject {
            put("kind", "playlist")
            put("id", id)
            put("title", title)
            put("url", "/playlist?list=$id")
            put("thumbnail", thumb)
            put("subtitle", subtitle)
            if (itemCount.isNotBlank()) put("item_count", itemCount)
        }
    }

    private fun parsePlaylistLockupViewModel(lv: JsonObject): JsonObject? {
        val id = lv["contentId"]?.asStr().orEmpty()
        val metaVm = lv["metadata"]?.asObj()?.get("lockupMetadataViewModel")?.asObj()
        val title = readText(metaVm?.get("title"))
        if (id.isBlank() || title.isBlank()) return null
        val contentImage = lv["contentImage"]
        val thumbVm = contentImage?.let { findFirstObject(it, "thumbnailViewModel") }
        val thumb = extractBestThumbUrl(thumbVm?.get("image")?.asObj()?.get("sources"))
        var itemCount = ""
        if (contentImage != null) {
            val badges = mutableListOf<JsonObject>()
            collectObjectsByKey(contentImage, "thumbnailBadgeViewModel", badges)
            for (b in badges) {
                val t = b["text"]?.asStr()?.trim().orEmpty()
                if (t.isNotBlank()) {
                    itemCount = t
                    break
                }
            }
        }
        val rows = metaVm?.get("metadata")?.asObj()
            ?.get("contentMetadataViewModel")?.asObj()
            ?.get("metadataRows")?.asArr().orEmpty()
        val subtitle = rows.mapNotNull { row ->
            row.asObj()?.get("metadataParts")?.asArr().orEmpty()
                .mapNotNull { part -> readText(part.asObj()?.get("text")).takeIf { it.isNotBlank() } }
                .joinToString(" · ")
                .takeIf { it.isNotBlank() }
        }.joinToString(" · ")
        return buildJsonObject {
            put("kind", "playlist")
            put("id", id)
            put("title", title)
            put("url", "/playlist?list=$id")
            put("thumbnail", thumb)
            put("subtitle", subtitle)
            if (itemCount.isNotBlank()) put("item_count", itemCount)
        }
    }

    private fun extractHomeContents(root: JsonObject): List<JsonElement> {
        val actions = root["onResponseReceivedActions"]?.asArr().orEmpty()
        for (action in actions) {
            val items = action.asObj()
                ?.get("appendContinuationItemsAction")?.asObj()
                ?.get("continuationItems")?.asArr()
            if (items != null && items.isNotEmpty()) return items
        }
        val grid = findFirstObject(root, "richGridRenderer")
        grid?.get("contents")?.asArr()?.let { if (it.isNotEmpty()) return it }
        val sectionList = findFirstObject(root, "sectionListRenderer")
        return sectionList?.get("contents")?.asArr().orEmpty()
    }

    private fun parseShortsShelf(container: JsonObject, insertIndex: Int): JsonObject? {
        val rawShorts = mutableListOf<JsonObject>()
        collectObjectsByKey(container, "shortsLockupViewModel", rawShorts)
        val rawReels = mutableListOf<JsonObject>()
        collectObjectsByKey(container, "reelItemRenderer", rawReels)
        if (rawShorts.isEmpty() && rawReels.isEmpty()) return null

        val seen = mutableSetOf<String>()
        val items = mutableListOf<JsonObject>()
        for (sv in rawShorts) {
            val id = sv["onTap"]?.asObj()
                ?.get("innertubeCommand")?.asObj()
                ?.get("reelWatchEndpoint")?.asObj()
                ?.get("videoId")?.asStr().orEmpty()
            if (id.isBlank() || !seen.add(id)) continue
            val overlayMeta = sv["overlayMetadata"]?.asObj()
            val title = readText(overlayMeta?.get("primaryText"))
                .ifBlank { sv["accessibilityText"]?.asStr().orEmpty() }
            if (title.isBlank()) continue
            val views = readText(overlayMeta?.get("secondaryText"))
            val thumb = extractBestThumbUrl(
                sv["thumbnailViewModel"]?.asObj()
                    ?.get("thumbnailViewModel")?.asObj()
                    ?.get("image")?.asObj()?.get("sources")
                    ?: sv["thumbnail"]?.asObj()?.get("sources")
                    ?: sv["onTap"]?.asObj()?.get("innertubeCommand")?.asObj()
                        ?.get("reelWatchEndpoint")?.asObj()
                        ?.get("thumbnail")?.asObj()?.get("thumbnails"),
            )
            val (notInterested, dontRecommend) = extractFeedbackTokens(sv)
            items.add(buildJsonObject {
                put("video_id", id)
                put("title", title)
                put("artist", "")
                put("duration", "")
                put("thumbnail", thumb)
                if (views.isNotBlank()) put("line1", views)
                notInterested?.let { put("not_interested_token", it) }
                dontRecommend?.let { put("dont_recommend_channel_token", it) }
            })
        }
        for (rv in rawReels) {
            val id = rv["videoId"]?.asStr().orEmpty()
            if (id.isBlank() || !seen.add(id)) continue
            val title = readText(rv["headline"])
            if (title.isBlank()) continue
            val views = readText(rv["viewCountText"])
            val thumb = extractBestThumbUrl(rv["thumbnail"]?.asObj()?.get("thumbnails"))
            val (notInterested, dontRecommend) = extractFeedbackTokens(rv)
            items.add(buildJsonObject {
                put("video_id", id)
                put("title", title)
                put("artist", "")
                put("duration", "")
                put("thumbnail", thumb)
                if (views.isNotBlank()) put("line1", views)
                notInterested?.let { put("not_interested_token", it) }
                dontRecommend?.let { put("dont_recommend_channel_token", it) }
            })
        }
        if (items.isEmpty()) return null
        val shelfTitle = readText(
            findFirstObject(container, "richShelfRenderer")?.get("title")
                ?: container["title"],
        ).ifBlank { "Shorts" }
        return buildJsonObject {
            put("insert_index", insertIndex)
            put("title", shelfTitle)
            put("items", JsonArray(items))
        }
    }

    private fun parseHomeVideoItem(content: JsonObject): JsonObject? {
        content["videoRenderer"]?.asObj()?.let { return parseVideoRenderer(it) }
        content["lockupViewModel"]?.asObj()?.let { return parseLockupViewModel(it) }
        return null
    }

    private fun parseVideoRenderer(v: JsonObject): JsonObject? {
        val id = v["videoId"]?.asStr().orEmpty()
        val title = readText(v["title"])
        if (id.isBlank() || title.isBlank()) return null
        val artist = readText(v["ownerText"] ?: v["shortBylineText"] ?: v["longBylineText"])
            .ifBlank { "YouTube" }
        var duration = readText(v["lengthText"])
        val thumb = extractBestThumbUrl(v["thumbnail"]?.asObj()?.get("thumbnails"))
        val channelBrowseId = (v["ownerText"] ?: v["longBylineText"] ?: v["shortBylineText"])
            ?.asObj()?.get("runs")?.asArr()?.firstOrNull()?.asObj()
            ?.get("navigationEndpoint")?.asObj()
            ?.get("browseEndpoint")?.asObj()
            ?.get("browseId")?.asStr()
        val channelUrl = channelBrowseId?.takeIf { it.startsWith("UC") }?.let { "/channel/$it" }
        val channelAvatar = extractBestThumbUrl(
            v["channelThumbnailSupportedRenderers"]?.asObj()
                ?.get("channelThumbnailWithLinkRenderer")?.asObj()
                ?.get("thumbnail")?.asObj()?.get("thumbnails"),
        )
        val views = readText(v["shortViewCountText"] ?: v["viewCountText"])
        val published = readText(v["publishedTimeText"])
        val line2 = listOf(views, published).filter { it.isNotBlank() }.joinToString(" · ")
        var isLive = false
        var watchedPercent: Int? = null
        for (badge in v["badges"]?.asArr().orEmpty()) {
            val style = badge.asObj()?.get("metadataBadgeRenderer")?.asObj()?.get("style")?.asStr()
            if (style == "BADGE_STYLE_TYPE_LIVE_NOW") isLive = true
        }
        for (overlay in v["thumbnailOverlays"]?.asArr().orEmpty()) {
            val ov = overlay.asObj() ?: continue
            val timeOverlay = ov["thumbnailOverlayTimeStatusRenderer"]?.asObj()
            if (timeOverlay != null) {
                val timeStyle = timeOverlay["style"]?.asStr().orEmpty()
                if (timeStyle == "LIVE") {
                    isLive = true
                } else if (duration.isBlank()) {
                    val overlayText = readText(timeOverlay["text"]).trim()
                    if (CLOCK_DURATION_REGEX.matches(overlayText)) {
                        duration = overlayText
                    }
                }
            }
            ov["thumbnailOverlayResumePlaybackRenderer"]?.asObj()
                ?.get("percentDurationWatched")?.jsonPrimitive?.content?.toIntOrNull()
                ?.let { watchedPercent = it }
        }
        val (notInterested, dontRecommend) = extractFeedbackTokens(v["menu"] ?: v)
        return buildJsonObject {
            put("video_id", id)
            put("title", title)
            put("artist", artist)
            put("duration", if (isLive) "" else duration)
            put("thumbnail", thumb)
            if (isLive) put("is_live", true)
            if (line2.isNotBlank()) put("line2", line2)
            watchedPercent?.let { put("watched_percent", it) }
            channelUrl?.let { put("channel_url", it) }
            if (channelAvatar.isNotBlank()) put("channel_avatar", channelAvatar)
            notInterested?.let { put("not_interested_token", it) }
            dontRecommend?.let { put("dont_recommend_channel_token", it) }
        }
    }

    private fun parseLockupViewModel(lv: JsonObject): JsonObject? {
        val contentType = lv["contentType"]?.asStr().orEmpty()
        if (contentType.isNotBlank() && contentType != "LOCKUP_CONTENT_TYPE_VIDEO") return null
        val watchVideoId = lv["rendererContext"]?.asObj()
            ?.get("commandContext")?.asObj()
            ?.get("onTap")?.asObj()
            ?.get("innertubeCommand")?.asObj()
            ?.get("watchEndpoint")?.asObj()
            ?.get("videoId")?.asStr()
        val id = (watchVideoId ?: lv["contentId"]?.asStr()).orEmpty()
        val metaVm = lv["metadata"]?.asObj()?.get("lockupMetadataViewModel")?.asObj()
        val title = readText(metaVm?.get("title"))
        if (id.isBlank() || title.isBlank()) return null

        val rows = metaVm?.get("metadata")?.asObj()
            ?.get("contentMetadataViewModel")?.asObj()
            ?.get("metadataRows")?.asArr().orEmpty()
        val rowTexts = rows.map { row ->
            row.asObj()?.get("metadataParts")?.asArr().orEmpty()
                .mapNotNull { part -> readText(part.asObj()?.get("text")).takeIf { it.isNotBlank() } }
                .joinToString(" · ")
        }.filter { it.isNotBlank() }
        val artist = rowTexts.firstOrNull().orEmpty().ifBlank { "YouTube" }
        val line2 = rowTexts.drop(1).joinToString(" · ")

        val contentImage = lv["contentImage"]
        val thumbVm = contentImage?.asObj()?.get("thumbnailViewModel")?.asObj()
            ?: contentImage?.let { findFirstObject(it, "thumbnailViewModel") }
        val thumb = extractBestThumbUrl(thumbVm?.get("image")?.asObj()?.get("sources"))
        var duration = ""
        var isLive = false
        var watchedPercent: Int? = null
        if (contentImage != null) {
            val badgeVms = mutableListOf<JsonObject>()
            collectObjectsByKey(contentImage, "thumbnailBadgeViewModel", badgeVms)
            for (bvm in badgeVms) {
                val style = bvm["badgeStyle"]?.asStr().orEmpty()
                val text = bvm["text"]?.asStr()?.trim().orEmpty()
                if (style.contains("LIVE", ignoreCase = true)) {
                    isLive = true
                } else if (duration.isBlank() && CLOCK_DURATION_REGEX.matches(text)) {
                    duration = text
                }
            }
            findFirstObject(contentImage, "thumbnailOverlayProgressBarViewModel")
                ?.get("startPercent")?.jsonPrimitive?.content?.toIntOrNull()
                ?.let { watchedPercent = it }
        }
        val avatarVm = metaVm?.get("image")?.asObj()?.get("decoratedAvatarViewModel")?.asObj()
        val channelAvatar = extractBestThumbUrl(
            avatarVm?.get("avatar")?.asObj()?.get("avatarViewModel")?.asObj()
                ?.get("image")?.asObj()?.get("sources"),
        )
        val channelBrowseId = avatarVm?.get("rendererContext")?.asObj()
            ?.get("commandContext")?.asObj()
            ?.get("onTap")?.asObj()
            ?.get("innertubeCommand")?.asObj()
            ?.get("browseEndpoint")?.asObj()
            ?.get("browseId")?.asStr()
        val channelUrl = channelBrowseId?.takeIf { it.startsWith("UC") }?.let { "/channel/$it" }
        val (notInterested, dontRecommend) = extractFeedbackTokens(metaVm ?: lv)

        return buildJsonObject {
            put("video_id", id)
            put("title", title)
            put("artist", artist)
            put("duration", if (isLive) "" else duration)
            put("thumbnail", thumb)
            if (isLive) put("is_live", true)
            if (line2.isNotBlank()) put("line2", line2)
            watchedPercent?.let { put("watched_percent", it) }
            channelUrl?.let { put("channel_url", it) }
            if (channelAvatar.isNotBlank()) put("channel_avatar", channelAvatar)
            notInterested?.let { put("not_interested_token", it) }
            dontRecommend?.let { put("dont_recommend_channel_token", it) }
        }
    }

    private fun extractBestThumbUrl(el: JsonElement?): String {
        val arr = el.asArr() ?: return ""
        val url = arr.lastOrNull()?.asObj()?.get("url")?.asStr().orEmpty()
        return if (url.isBlank()) "" else normalizeThumbUrl(url)
    }

    private fun extractFeedbackTokens(el: JsonElement): Pair<String?, String?> {
        var notInterested: String? = null
        var dontRecommend: String? = null

        val legacyItems = mutableListOf<JsonObject>()
        collectObjectsByKey(el, "menuServiceItemRenderer", legacyItems)
        for (item in legacyItems) {
            val token = item["serviceEndpoint"]?.asObj()
                ?.get("feedbackEndpoint")?.asObj()
                ?.get("feedbackToken")?.asStr()
                ?: continue
            val iconType = item["icon"]?.asObj()?.get("iconType")?.asStr().orEmpty()
            val label = readText(item["text"])
            if (notInterested == null && isNotInterestedMenu(iconType, label)) {
                notInterested = token
            } else if (dontRecommend == null && isDontRecommendChannelMenu(iconType, label)) {
                dontRecommend = token
            }
        }

        val modernItems = mutableListOf<JsonObject>()
        collectObjectsByKey(el, "listItemViewModel", modernItems)
        for (item in modernItems) {
            val token = findFeedbackToken(item) ?: continue
            val label = readText(item["title"])
            val iconName = item["leadingImage"]?.asObj()
                ?.get("sources")?.asArr()?.firstOrNull()?.asObj()
                ?.get("clientResource")?.asObj()
                ?.get("imageName")?.asStr().orEmpty()
            if (notInterested == null && isNotInterestedMenu(iconName, label)) {
                notInterested = token
            } else if (dontRecommend == null && isDontRecommendChannelMenu(iconName, label)) {
                dontRecommend = token
            }
        }
        return notInterested to dontRecommend
    }

    private fun isNotInterestedMenu(icon: String, label: String): Boolean =
        icon.equals("NOT_INTERESTED", ignoreCase = true) ||
            icon.equals("DO_NOT_DISTURB", ignoreCase = true) ||
            label.contains("관심 없음") ||
            label.contains("Not interested", ignoreCase = true)

    private fun isDontRecommendChannelMenu(icon: String, label: String): Boolean =
        icon.equals("REMOVE_CIRCLE", ignoreCase = true) ||
            icon.equals("BLOCK", ignoreCase = true) ||
            icon.equals("DONT_RECOMMEND_CHANNEL", ignoreCase = true) ||
            label.contains("채널 추천 안함") ||
            label.contains("채널 추천 안 함") ||
            label.contains("Don't recommend channel", ignoreCase = true)

    private fun findFeedbackToken(el: JsonElement): String? {
        val ep = findFirstObject(el, "feedbackEndpoint") ?: return null
        return ep["feedbackToken"]?.asStr()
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

    suspend fun fetchSearchSuggestions(query: String): List<String> {
        val trimmed = query.trim()
        if (trimmed.isEmpty()) return emptyList()
        val encoded = URLEncoder.encode(trimmed, "UTF-8")
        val req = RequestBuilder()
            .url("https://suggestqueries-clients6.youtube.com/complete/search?client=youtube&ds=yt&hl=ko&gl=KR&q=$encoded")
            .header("User-Agent", DESKTOP_UA)
            .header("Accept-Language", "ko-KR,ko;q=0.9,en-US;q=0.8,en;q=0.7")
            .build()
        val response = httpClient.execute(req)
        if (response.code !in 200..299) return emptyList()
        val text = response.body.string()
        val start = text.indexOf('[')
        val end = text.lastIndexOf(']')
        if (start < 0 || end <= start) return emptyList()
        val root = json.parseToJsonElement(text.substring(start, end + 1)).jsonArray
        val rawItems = root.getOrNull(1) as? JsonArray ?: return emptyList()
        val seen = LinkedHashSet<String>()
        for (entry in rawItems) {
            val suggestion = when (entry) {
                is JsonArray -> entry.firstOrNull()?.asStr()
                is JsonPrimitive -> entry.asStr()
                else -> null
            }?.trim()
            if (!suggestion.isNullOrEmpty()) {
                seen.add(suggestion)
                if (seen.size >= 10) break
            }
        }
        return seen.toList()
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
        private val CLOCK_DURATION_REGEX = Regex("^\\d+(:\\d{1,2}){1,2}$")
    }
}
