package io.replicamedia.replica.backend

import io.ymusic.download.Ffmpeg
import io.ymusic.download.SabrSpecBuilder
import io.ymusic.dynamicengine.DynamicEngineManager
import io.ymusic.dynamicengine.player.DynamicEnginePlayer
import io.ymusic.dynamicengine.yt.YtFeedItem
import io.ymusic.dynamicengine.yt.YtFeedPage
import io.ymusic.dynamicengine.yt.YtPlaylistTarget
import io.ymusic.dynamicengine.yt.YtVideoDetails
import io.ymusic.dynamicengine.yt.addToPlaylist
import io.ymusic.dynamicengine.yt.createPlaylist
import io.ymusic.dynamicengine.yt.createComment
import io.ymusic.dynamicengine.yt.commentAction
import io.ymusic.dynamicengine.yt.editComment
import io.ymusic.dynamicengine.yt.extractAccountLibrary
import io.ymusic.dynamicengine.yt.extractChannelDetail
import io.ymusic.dynamicengine.yt.extractComments
import io.ymusic.dynamicengine.yt.extractHomeFeed
import io.ymusic.dynamicengine.yt.extractPlaylistDetail
import io.ymusic.dynamicengine.yt.extractTrendingMusicFeed
import io.ymusic.dynamicengine.yt.playlistTargets
import io.ymusic.dynamicengine.yt.extractVideoDetails
import io.ymusic.dynamicengine.yt.rateVideo
import io.ymusic.dynamicengine.yt.replyToComment
import io.ymusic.dynamicengine.yt.removeFromPlaylist
import io.ymusic.dynamicengine.yt.search
import io.ymusic.dynamicengine.yt.subscribeChannel
import io.ymusic.dynamicengine.yt.watchNext
import io.ymusic.dynamicengine.yt.ytAccountInfo
import io.ymusic.dynamicengine.yt.ytLocaleOptions
import io.ymusic.ytmedia.YOUTUBE_USER_AGENT
import io.ymusic.ytmedia.sabr.AdaptiveFormat
import io.ymusic.ytmedia.sabr.DownloadFile
import io.ymusic.ytmedia.sabr.SabrProgress
import io.ymusic.ytmedia.sabr.SabrSession
import io.ymusic.ytmedia.sabr.SabrTrack
import kmphttp.KmpHttpClient
import kmphttp.RequestBuilder
import kmphttp.asyncSource
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.sync.withPermit
import kotlinx.coroutines.ensureActive
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.put
import okio.Buffer
import okio.BufferedSink
import okio.appendingSink
import okio.buffer
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap

class ReplicaBackend(
    private val httpClient: KmpHttpClient,
    private val cookieProvider: () -> String,
    private val engineManager: DynamicEngineManager,
    private val playerEngineFactory: () -> DynamicEnginePlayer,
    private val ffmpegBinaryPath: String? = null,
    private val cacheDirectory: File? = null,
    val coreVersion: String = "0.6.1",
) {
    private val ffmpeg: Ffmpeg? = ffmpegBinaryPath?.takeIf { it.isNotBlank() }?.let(::Ffmpeg)
    private val json = Json { ignoreUnknownKeys = true }
    private val innertube = InnertubeSupplement(httpClient, cookieProvider)
    private val updateAndLogs = UpdateAndLogs(httpClient)

    private val playerMutex = Mutex()
    private var cachedPlayerEngine: DynamicEnginePlayer? = null
    private var playerInitialized = false

    private val trackProgress = ConcurrentHashMap<String, Pair<Long, Long>>()
    private val activeDownloads = ConcurrentHashMap<String, Job>()
    private val downloadCatalogs = ConcurrentHashMap<String, DownloadCatalog>()
    private fun catalog(directory: File) = downloadCatalogs.computeIfAbsent(directory.absolutePath) { DownloadCatalog(directory) }
    private val muxSlots = kotlinx.coroutines.sync.Semaphore(1)
    private val thumbnailStores = ConcurrentHashMap<String, ThumbnailStore>()
    private val channelDetailsCache = RequestCache<Pair<String, String>, JsonObject>()
    private val channelAvatarCache = java.util.Collections.synchronizedMap(
        object : LinkedHashMap<String, String>(16, 0.75f, true) {
            override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, String>?): Boolean = size > 256
        },
    )

    fun readUpdateDownloadProgress(): Pair<Long, Long> = updateAndLogs.readUpdateProgress()

    fun readTrackDownloadProgress(): Map<String, Pair<Long, Long>> = HashMap(trackProgress)

    fun cancelUpdateDownload() = updateAndLogs.cancelUpdateDownload()

    suspend fun preparePlayback() {
        playerMutex.withLock { ensurePlayerEngine() }
    }

    suspend fun closePlayback() {
        playerMutex.withLock {
            val player = cachedPlayerEngine
            cachedPlayerEngine = null
            playerInitialized = false
            player?.close()
        }
    }

    private suspend fun ensurePlayerEngine(): DynamicEnginePlayer {
        val existing = cachedPlayerEngine
        if (existing != null && playerInitialized) return existing
        val created = existing ?: playerEngineFactory().also { cachedPlayerEngine = it }
        if (!playerInitialized) {
            created.init()
            playerInitialized = true
        }
        return created
    }

    private fun thumbnailStore(cacheDir: File): ThumbnailStore =
        thumbnailStores.computeIfAbsent(cacheDir.absolutePath) { ThumbnailStore(cacheDir) }

    suspend fun trimThumbnails(cacheDir: File) = thumbnailStore(cacheDir).trim()

    suspend fun fetchThumbnail(url: String, cacheDir: File, cacheKey: String? = null): String? {
        if (!url.startsWith("https://") && !url.startsWith("http://")) return null
        return try {
            thumbnailStore(cacheDir).get(url, cacheKey) { temporary ->
                val request = RequestBuilder().url(url).get().header("User-Agent", YOUTUBE_USER_AGENT).build()
                val response = httpClient.execute(request)
                val source = response.body.asyncSource()
                try {
                    check(response.code in 200..299) { "썸네일 요청에 실패했습니다." }
                    val buffer = Buffer()
                    FileOutputStream(temporary).use { output ->
                        while (true) {
                            val read = source.read(buffer, 32L * 1024L)
                            if (read <= 0L) break
                            output.write(buffer.readByteArray())
                        }
                    }
                } finally {
                    source.close()
                }
            }.absolutePath
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            null
        }
    }

    suspend fun invoke(requestJson: String): String {
        return try {
            val req = json.parseToJsonElement(requestJson).jsonObject
            val op = req["op"]?.jsonPrimitive?.content
                ?: return errorJson("?붿껌??op ?꾨뱶媛 ?놁뒿?덈떎.")
            val data = dispatch(op, req)
            buildJsonObject {
                put("ok", true)
                put("data", data)
            }.toString()
        } catch (ce: CancellationException) {
            throw ce
        } catch (t: Throwable) {
            errorJson(t.message ?: t.javaClass.simpleName)
        }
    }

    private fun errorJson(message: String): String = buildJsonObject {
        put("ok", false)
        put("error", message)
    }.toString()

    private suspend fun dispatch(op: String, req: JsonObject): JsonObject = when (op) {
        "search" -> handleSearch(req)
        "search_suggestions" -> {
            val query = req["query"]?.jsonPrimitive?.content.orEmpty().trim()
            val items = if (query.isEmpty()) {
                emptyList()
            } else {
                runCatching { innertube.fetchSearchSuggestions(query) }.getOrDefault(emptyList())
            }
            buildJsonObject {
                put("suggestions", buildJsonArray {
                    for (item in items) add(JsonPrimitive(item))
                })
            }
        }
        "video_playlist_targets" -> {
            require(cookieProvider().isNotBlank()) { "YouTube 로그인이 필요합니다." }
            val targets = engineManager.playlistTargets(req.getValue("video_id").jsonPrimitive.content)
            buildJsonObject {
                put("playlists", buildJsonArray {
                    for (target in targets) add(buildJsonObject {
                        put("id", target.playlistId)
                        put("title", target.title)
                        put("contains_video", target.containsVideo)
                    })
                })
            }
        }
        "popular_music" -> {
            val country = req["country"]?.jsonPrimitive?.content?.trim()?.uppercase()
                ?.takeIf { it.length == 2 }
            if (country != null) {
                innertube.fetchMusicHub(gl = country)
            } else {
                musicFeedJson(engineManager.extractTrendingMusicFeed(
                    refresh = req["refresh"]?.jsonPrimitive?.boolean == true,
                ))
            }
        }
        "music_regions" -> {
            val locales = engineManager.ytLocaleOptions()
            buildJsonObject {
                put("current_gl", locales.gl)
                put("regions", buildJsonArray {
                    for (option in locales.regions) {
                        add(buildJsonObject {
                            put("code", option.code)
                            put("label", option.label)
                        })
                    }
                })
            }
        }
        "music_playlist_tracks" -> {
            val url = req.getValue("url").jsonPrimitive.content
            require(url.startsWith("/playlist?")) { "올바른 재생목록 주소가 필요합니다." }
            videoFeedJson(engineManager.extractPlaylistDetail(url, continuation = req["continuation"]?.jsonPrimitive?.content))
        }
        "home_feed" -> {
            val continuation = req["continuation"]?.jsonPrimitive?.content
            val refresh = req["refresh"]?.jsonPrimitive?.boolean == true
            val session = req["session"]?.jsonObject
            val supplement = runCatching {
                innertube.fetchHomeFeed(
                    continuation = continuation,
                    auth = session,
                    refresh = refresh,
                )
            }.getOrNull()
            val supplementTracks = supplement?.get("tracks")?.jsonArray
            if (supplement != null && supplementTracks != null && supplementTracks.isNotEmpty()) {
                supplement
            } else {
                videoFeedJson(
                    engineManager.extractHomeFeed(
                        continuation = continuation,
                        refresh = refresh,
                    ),
                )
            }
        }
        "video_feedback" -> {
            val token = req.getValue("feedback_token").jsonPrimitive.content
            require(token.isNotBlank()) { "피드백 토큰이 필요합니다." }
            innertube.sendFeedback(token, req["session"]?.jsonObject)
            buildJsonObject { put("ok", true) }
        }
        "watch_history" -> {
            require(cookieProvider().isNotBlank()) { "YouTube 로그인이 필요합니다." }
            videoFeedJson(engineManager.extractChannelDetail(
                url = "/feed/history",
                continuation = req["continuation"]?.jsonPrimitive?.content,
            ))
        }
        "subscriptions" -> {
            require(cookieProvider().isNotBlank()) { "YouTube 로그인이 필요합니다." }
            subscriptionsFeedJson(engineManager.extractChannelDetail(
                url = "/feed/subscriptions",
                continuation = req["continuation"]?.jsonPrimitive?.content,
            ))
        }
        "channel_page" -> {
            val url = req.getValue("url").jsonPrimitive.content
            require(url.startsWith("/channel/")) { "올바른 채널 주소가 필요합니다." }
            val continuation = req["continuation"]?.jsonPrimitive?.content
            val page = engineManager.extractChannelDetail(url = url, continuation = continuation)
            val base = channelPageJson(page)
            val channelId = page.pageHeader?.channelId
                ?: url.removePrefix("/channel/").substringBefore('/').substringBefore('?')
            val extra = if (continuation == null && page.pageHeader != null && channelId.startsWith("UC")) {
                runCatching { innertube.fetchChannelExtra(channelId, req["session"]?.jsonObject) }.getOrNull()
            } else null
            if (extra == null) base else buildJsonObject {
                for ((k, v) in base) put(k, v)
                put("extra", extra)
            }
        }
        "channel_about" -> {
            val channelId = req.getValue("channel_id").jsonPrimitive.content
            require(channelId.startsWith("UC")) { "올바른 채널 ID가 필요합니다." }
            innertube.fetchChannelAbout(
                channelId = channelId,
                aboutToken = req["about_token"]?.jsonPrimitive?.content,
                auth = req["session"]?.jsonObject,
            )
        }
        "channel_posts" -> {
            val channelId = req.getValue("channel_id").jsonPrimitive.content
            require(channelId.startsWith("UC")) { "올바른 채널 ID가 필요합니다." }
            innertube.fetchChannelPosts(
                channelId = channelId,
                params = req["params"]?.jsonPrimitive?.content,
                continuation = req["continuation"]?.jsonPrimitive?.content,
                auth = req["session"]?.jsonObject,
            )
        }
        "channel_latest_videos" -> {
            val url = req.getValue("url").jsonPrimitive.content
            require(url.startsWith("/channel/")) { "올바른 채널 주소가 필요합니다." }
            val continuation = req["continuation"]?.jsonPrimitive?.content
            if (continuation != null) {
                videoFeedJson(
                    engineManager.extractChannelDetail(url = url, continuation = continuation),
                    sortNewestFirst = true,
                )
            } else {
                val rootPage = engineManager.extractChannelDetail(url = url)
                val videosTabUrl = rootPage.pageTabs.firstOrNull { tab ->
                    val tabUrl = tab.url.orEmpty()
                    tabUrl.contains("/videos") ||
                        tab.title.equals("동영상", ignoreCase = true) ||
                        tab.title.equals("Videos", ignoreCase = true)
                }?.url
                val targetPage = if (videosTabUrl != null) {
                    runCatching { engineManager.extractChannelDetail(url = videosTabUrl) }.getOrDefault(rootPage)
                } else {
                    rootPage
                }
                videoFeedJson(targetPage, sortNewestFirst = true)
            }
        }
        "account_playlists" -> {
            require(cookieProvider().isNotBlank()) { "YouTube 로그인이 필요합니다." }
            val page = engineManager.extractChannelDetail("/feed/playlists", continuation = req["continuation"]?.jsonPrimitive?.content)
            buildJsonObject {
                put("playlists", buildJsonArray {
                    for (item in page.sections.flatMap { it.items }.filter { it.kind == YtFeedItem.KIND_PLAYLIST }.distinctBy { it.id }) {
                        add(buildJsonObject {
                            put("id", item.id)
                            put("title", item.title)
                            put("url", item.url ?: "/playlist?list=${item.id}")
                            put("subtitle", listOfNotNull(item.subtitleLine1, item.subtitleLine2).distinct().joinToString(" · "))
                            put("thumbnail", item.thumbs.lastOrNull()?.url.orEmpty())
                            put("item_count", item.itemCount.orEmpty())
                        })
                    }
                })
                page.continuation?.let { put("continuation", it) }
                page.emptyMessage?.let { put("empty_message", it) }
            }
        }
        "account_playlist_videos" -> {
            require(cookieProvider().isNotBlank()) { "YouTube 로그인이 필요합니다." }
            val url = req.getValue("url").jsonPrimitive.content
            require(url.startsWith("/playlist?")) { "올바른 재생목록 주소가 필요합니다." }
            videoFeedJson(engineManager.extractPlaylistDetail(url, continuation = req["continuation"]?.jsonPrimitive?.content))
        }
        "video_details" -> videoDetails(req.getValue("video_id").jsonPrimitive.content)
        "video_storyboard" -> {
            val videoId = req.getValue("video_id").jsonPrimitive.content
            val spec = runCatching {
                innertube.fetchVideoStoryboard(videoId, req["session"]?.jsonObject)
            }.getOrNull()
            buildJsonObject {
                spec?.takeIf { it.isNotBlank() }?.let { put("spec", it) }
            }
        }
        "related_videos" -> relatedVideos(req.getValue("video_id").jsonPrimitive.content)
        "video_comments" -> videoComments(req.getValue("continuation").jsonPrimitive.content)
        "video_comment_create" -> {
            require(cookieProvider().isNotBlank()) { "댓글을 작성하려면 YouTube 로그인이 필요합니다." }
            val comment = engineManager.createComment(commentToken(req), commentText(req))
            buildJsonObject { put("comment", VideoWatchData.comment(comment)) }
        }
        "video_comment_reply" -> {
            require(cookieProvider().isNotBlank()) { "답글을 작성하려면 YouTube 로그인이 필요합니다." }
            val comment = engineManager.replyToComment(commentToken(req), commentText(req))
            buildJsonObject { put("comment", VideoWatchData.comment(comment)) }
        }
        "video_comment_action" -> {
            require(cookieProvider().isNotBlank()) { "댓글을 변경하려면 YouTube 로그인이 필요합니다." }
            engineManager.commentAction(commentToken(req))
            buildJsonObject {}
        }
        "video_comment_edit" -> {
            require(cookieProvider().isNotBlank()) { "댓글을 수정하려면 YouTube 로그인이 필요합니다." }
            engineManager.editComment(commentToken(req), commentText(req))
            buildJsonObject {}
        }
        "video_channel" -> videoChannel(req.getValue("url").jsonPrimitive.content)
        "rate_video" -> {
            val status = req.getValue("status").jsonPrimitive.content
            require(status in setOf(YtVideoDetails.LIKE, YtVideoDetails.DISLIKE, YtVideoDetails.INDIFFERENT))
            engineManager.rateVideo(
                req.getValue("video_id").jsonPrimitive.content,
                status,
                req.getValue("token").jsonPrimitive.content,
            )
            buildJsonObject {}
        }
        "subscribe_video_channel" -> {
            channelDetailsCache.clear()
            engineManager.subscribeChannel(
                req.getValue("channel_id").jsonPrimitive.content,
                req.getValue("subscribed").jsonPrimitive.boolean,
            )
            channelDetailsCache.clear()
            buildJsonObject {}
        }
        "account_profile" -> handleAccountProfile()
        "list_playlists" -> handleListPlaylists()
        "playlist_tracks" -> handlePlaylistTracks(req)
        "create_playlist" -> handleCreatePlaylist(req)
        "rename_playlist" -> handleRenamePlaylist(req)
        "delete_playlist" -> handleDeletePlaylist(req)
        "add_to_playlist" -> handleAddToPlaylist(req)
        "remove_from_playlist" -> handleRemoveFromPlaylist(req)
        "sync_playlist_tracks" -> handleSyncPlaylistTracks(req)
        "download_track" -> handleDownloadTrack(req)
        "delete_downloaded_batch" -> {
            val directory = File(req.getValue("storage_dir").jsonPrimitive.content)
            val ids = req.getValue("video_ids").jsonArray.map { it.jsonPrimitive.content }
            val deleted = ids.filter { id -> runCatching { catalog(directory).remove(id) }.isSuccess }
            buildJsonObject { put("deleted_ids", JsonArray(deleted.map(::JsonPrimitive))) }
        }
        "list_downloaded" -> handleListDownloaded(req)
        "delete_downloaded" -> handleDeleteDownloaded(req)
        "storage_usage" -> handleStorageUsage(req)
        "check_update" -> handleCheckUpdate(req)
        "download_update" -> handleDownloadUpdate(req)
        "enqueue_error_report" -> handleEnqueueErrorReport(req)
        "list_error_reports" -> handleListErrorReports(req)
        "clear_error_reports" -> handleClearErrorReports(req)
        else -> throw IllegalArgumentException("吏?먰븯吏 ?딅뒗 ?붿껌?낅땲?? $op")
    }

    private suspend fun handleSearch(req: JsonObject): JsonObject {
        val query = req["query"]?.jsonPrimitive?.content?.trim().orEmpty()
        if (query.isEmpty()) return buildJsonObject { put("tracks", JsonArray(emptyList())) }
        val continuation = req["continuation"]?.jsonPrimitive?.content
        return videoFeedJson(engineManager.search(
            query = query.takeIf { continuation == null },
            continuation = continuation,
        ))
    }

    private fun musicFeedJson(page: YtFeedPage): JsonObject = buildJsonObject {
        put("sections", buildJsonArray {
            for (section in page.sections) {
                val items = section.items.filter { it.kind == YtFeedItem.KIND_VIDEO || it.kind == YtFeedItem.KIND_PLAYLIST }
                if (items.isEmpty()) continue
                add(buildJsonObject {
                    put("title", section.header?.title.orEmpty())
                    put("items", buildJsonArray {
                        for (item in items) add(buildJsonObject {
                            put("kind", item.kind)
                            if (item.kind == YtFeedItem.KIND_VIDEO) {
                                for ((key, value) in trackJson(item)) put(key, value)
                            } else {
                                put("id", item.id)
                                put("title", item.title)
                                item.url?.let { put("url", it) }
                                put("thumbnail", item.thumbs.lastOrNull()?.url.orEmpty())
                                put("subtitle", listOfNotNull(item.subtitleLine1, item.subtitleLine2).distinct().joinToString(" · "))
                                item.itemCount?.let { put("item_count", it) }
                            }
                        })
                    })
                })
            }
        })
        page.emptyMessage?.let { put("empty_message", it) }
        page.partialErrorCode?.let { put("partial_error", it) }
    }

    private fun channelPageJson(page: YtFeedPage): JsonObject = buildJsonObject {
        page.pageHeader?.let { header ->
            val avatar = header.thumbs.lastOrNull()?.url.orEmpty()
            val banner = header.banner.lastOrNull()?.url.orEmpty()
            header.channelId?.let { id ->
                if (avatar.isNotBlank()) channelAvatarCache["/channel/$id"] = avatar
            }
            put("header", buildJsonObject {
                header.title?.let { put("title", it) }
                header.subtitleLine1?.let { put("line1", it) }
                header.subtitleLine2?.let { put("line2", it) }
                if (avatar.isNotBlank()) put("avatar", avatar)
                if (banner.isNotBlank()) put("banner", banner)
                header.channelId?.let { put("channel_id", it) }
                header.subscribed?.let { put("subscribed", it) }
            })
        }
        put("tabs", buildJsonArray {
            for (tab in page.pageTabs) {
                add(buildJsonObject {
                    put("title", tab.title)
                    tab.url?.let { put("url", it) }
                    put("home", tab.home)
                    put("selected", tab.selected)
                })
            }
        })
        put("chips", buildJsonArray {
            for (chip in page.chips) {
                add(buildJsonObject {
                    put("title", chip.title)
                    chip.token?.let { put("token", it) }
                    put("selected", chip.selected)
                })
            }
        })
        put("sort", buildJsonArray {
            for (chip in page.sort) {
                add(buildJsonObject {
                    put("title", chip.title)
                    chip.token?.let { put("token", it) }
                    put("selected", chip.selected)
                })
            }
        })
        put("sections", buildJsonArray {
            for (section in page.sections) {
                if (section.items.isEmpty()) continue
                add(buildJsonObject {
                    section.header?.title?.let { put("title", it) }
                    put("layout", section.layout)
                    put("items", buildJsonArray {
                        for (item in section.items) {
                            when (item.kind) {
                                YtFeedItem.KIND_VIDEO -> add(buildJsonObject {
                                    put("kind", "video")
                                    for ((key, value) in trackJson(item)) put(key, value)
                                    item.subtitleLine1?.let { put("line1", it) }
                                    item.subtitleLine2?.let { put("line2", it) }
                                    item.watchedPercent?.let { put("watched_percent", it) }
                                    channelUrlFor(item)?.let { url ->
                                        put("channel_url", url)
                                        channelAvatarCache[url]?.let { put("channel_avatar", it) }
                                    }
                                })
                                YtFeedItem.KIND_PLAYLIST -> add(buildJsonObject {
                                    put("kind", "playlist")
                                    put("id", item.id)
                                    put("title", item.title)
                                    put("url", item.url ?: "/playlist?list=${item.id}")
                                    put("subtitle", listOfNotNull(item.subtitleLine1, item.subtitleLine2).distinct().joinToString(" · "))
                                    put("thumbnail", item.thumbs.lastOrNull()?.url.orEmpty())
                                    put("item_count", item.itemCount.orEmpty())
                                })
                                YtFeedItem.KIND_CHANNEL -> add(buildJsonObject {
                                    put("kind", "channel")
                                    put("id", item.id)
                                    put("title", item.title)
                                    put("url", item.url ?: "/channel/${item.id}")
                                    put("avatar", item.thumbs.lastOrNull()?.url.orEmpty())
                                    put("subtitle", listOfNotNull(item.subtitleLine1, item.subtitleLine2).distinct().joinToString(" · "))
                                })
                            }
                        }
                    })
                })
            }
        })
        page.continuation?.let { put("continuation", it) }
        page.emptyMessage?.let { put("empty_message", it) }
    }

    private fun subscriptionsFeedJson(page: YtFeedPage): JsonObject = buildJsonObject {
        put("channels", buildJsonArray {
            val seen = mutableSetOf<String>()
            for (section in page.sections) {
                for (item in section.items) {
                    if (item.kind != YtFeedItem.KIND_CHANNEL || !seen.add(item.id)) continue
                    val avatar = item.thumbs.lastOrNull()?.url.orEmpty()
                    val url = item.url ?: "/channel/${item.id}"
                    if (avatar.isNotBlank()) channelAvatarCache[url] = avatar
                    add(buildJsonObject {
                        put("id", item.id)
                        put("title", item.title)
                        put("url", url)
                        put("avatar", avatar)
                        put("is_live", item.live)
                    })
                }
            }
        })
        val feed = videoFeedJson(page, sortNewestFirst = true)
        for ((key, value) in feed) put(key, value)
    }

    private fun publishedAgeSeconds(item: YtFeedItem): Long {
        if (item.live) return 0L
        val combined = listOfNotNull(item.subtitleLine1, item.subtitleLine2).joinToString(" ")
        val lower = combined.lowercase()
        if (combined.contains("시청 중") || combined.contains("실시간") || lower.contains("watching") || lower.contains("live")) {
            return 0L
        }
        val koMatch = Regex("""(\d+)\s*(초|분|시간|일|주|개월|달|년)\s*전""").find(combined)
        if (koMatch != null) {
            val count = koMatch.groupValues[1].toLongOrNull() ?: return Long.MAX_VALUE
            val unit = when (koMatch.groupValues[2]) {
                "초" -> 1L
                "분" -> 60L
                "시간" -> 3600L
                "일" -> 86400L
                "주" -> 604800L
                "개월", "달" -> 2592000L
                "년" -> 31536000L
                else -> return Long.MAX_VALUE
            }
            return count * unit
        }
        val enMatch = Regex("""(\d+)\s*(second|minute|hour|day|week|month|year)s?\s+ago""").find(lower)
        if (enMatch != null) {
            val count = enMatch.groupValues[1].toLongOrNull() ?: return Long.MAX_VALUE
            val unit = when (enMatch.groupValues[2]) {
                "second" -> 1L
                "minute" -> 60L
                "hour" -> 3600L
                "day" -> 86400L
                "week" -> 604800L
                "month" -> 2592000L
                "year" -> 31536000L
                else -> return Long.MAX_VALUE
            }
            return count * unit
        }
        return Long.MAX_VALUE
    }

    private fun videoFeedJson(
        page: YtFeedPage,
        sortNewestFirst: Boolean = false,
    ): JsonObject = buildJsonObject {
        val seen = mutableSetOf<String>()
        val rawVideos = buildList {
            for (section in page.sections) {
                for (item in section.items) {
                    if (item.kind != YtFeedItem.KIND_VIDEO || !seen.add(item.id)) continue
                    add(item)
                }
            }
        }
        val videos = if (sortNewestFirst) {
            rawVideos.sortedWith(compareBy { publishedAgeSeconds(it) })
        } else {
            rawVideos
        }
        put("tracks", buildJsonArray {
            for (item in videos) {
                add(buildJsonObject {
                    for ((key, value) in trackJson(item)) put(key, value)
                    item.subtitleLine1?.let { put("line1", it) }
                    item.subtitleLine2?.let { put("line2", it) }
                    item.watchedPercent?.let { put("watched_percent", it) }
                    channelUrlFor(item)?.let { url ->
                        put("channel_url", url)
                        channelAvatarCache[url]?.let { put("channel_avatar", it) }
                    }
                })
            }
        })
        page.continuation?.let { put("continuation", it) }
        page.emptyMessage?.let { put("empty_message", it) }
    }

    private suspend fun videoDetails(videoId: String): JsonObject {
        val details = engineManager.extractVideoDetails(videoId)
        return VideoWatchData.details(details)
    }

    private suspend fun videoChannel(url: String): JsonObject = channelDetailsCache.get(url to cookieProvider()) {
        val header = engineManager.extractChannelDetail(url).pageHeader
        val avatar = header?.thumbs?.lastOrNull()?.url?.takeIf { it.isNotBlank() }
        if (avatar != null) channelAvatarCache[url] = avatar
        buildJsonObject {
            header?.title?.let { put("title", it) }
            header?.channelId?.let { put("id", it) }
            header?.subscribed?.let { put("subscribed", it) }
            header?.subtitleLine1?.takeIf { it.startsWith("@") }?.let { put("handle", it) }
            header?.subtitleLine1?.let { put("subtitle", it) }
            header?.subtitleLine2?.let { put("subtitle2", it) }
            avatar?.let { put("avatar", it) }
        }
    }

    private fun channelUrlFor(item: YtFeedItem): String? =
        item.channelUrl?.takeIf { it.isNotBlank() }
            ?: item.channelId?.takeIf { it.isNotBlank() }?.let { "/channel/$it" }

    private suspend fun videoComments(continuation: String): JsonObject {
        val page = engineManager.extractComments(continuation)
        return VideoWatchData.comments(page)
    }

    private fun commentToken(req: JsonObject): String =
        req.getValue("token").jsonPrimitive.content.also {
            require(it.isNotBlank()) { "댓글 작업 토큰이 필요합니다." }
        }

    private fun commentText(req: JsonObject): String =
        req.getValue("text").jsonPrimitive.content.also {
            require(it.isNotBlank()) { "댓글 내용을 입력하세요." }
        }

    private suspend fun relatedVideos(videoId: String): JsonObject {
        val page = engineManager.watchNext(videoId)
        val related = page.sections.flatMap { it.items }
            .filter { it.kind == YtFeedItem.KIND_VIDEO && it.id != videoId }
            .distinctBy { it.id }
        return buildJsonObject {
            put("videos", JsonArray(related.map { item ->
                buildJsonObject {
                    for ((key, value) in trackJson(item)) put(key, value)
                    item.subtitleLine1?.let { put("line1", it) }
                    item.subtitleLine2?.let { put("line2", it) }
                    channelUrlFor(item)?.let { url ->
                        put("channel_url", url)
                        channelAvatarCache[url]?.let { put("channel_avatar", it) }
                    }
                }
            }))
        }
    }

    private suspend fun handleAccountProfile(): JsonObject {
        val info = engineManager.ytAccountInfo(refresh = true)
        return buildJsonObject {
            put("profile", buildJsonObject {
                put("signed_in", info.signedIn)
                put("name", info.name.orEmpty())
                put("handle", info.handle.orEmpty())
                put("avatar_url", info.thumbs.lastOrNull()?.url.orEmpty())
            })
        }
    }

    private suspend fun handleListPlaylists(): JsonObject {
        val playlists = mutableListOf<JsonObject>()
        val seen = mutableSetOf<String>()
        var continuation: String? = null
        val seenPages = mutableSetOf<String>()
        while (true) {
            val page = engineManager.extractAccountLibrary(continuation = continuation)
            for (section in page.sections) {
                for (item in section.items) {
                    if (item.kind != YtFeedItem.KIND_PLAYLIST) continue
                    val id = item.id.trim()
                    if (id.isEmpty() || !seen.add(id)) continue
                    if (!PlaylistRules.isReplicaPlaylist(item.title)) continue
                    val count = item.itemCount?.filter { it.isDigit() }?.toIntOrNull() ?: 0
                    playlists.add(
                        buildJsonObject {
                            put("id", id)
                            put("remote_title", item.title)
                            put("display_title", PlaylistRules.toDisplayTitle(item.title))
                            put("track_count", count)
                            put("thumbnail", item.thumbs.lastOrNull()?.url.orEmpty())
                        },
                    )
                }
            }
            val next = page.continuation
            if (next.isNullOrBlank()) break
            check(seenPages.add(next)) { "蹂닿????섏씠吏媛 諛섎났?섏뿀?듬땲??" }
            continuation = next
        }
        return buildJsonObject { put("playlists", JsonArray(playlists)) }
    }

    private suspend fun fetchAllPlaylistItems(playlistId: String): List<YtFeedItem> {
        val out = mutableListOf<YtFeedItem>()
        var continuation: String? = null
        val seenContinuations = mutableSetOf<String>()
        while (true) {
            val page = engineManager.extractPlaylistDetail(
                url = "/playlist?list=$playlistId",
                continuation = continuation,
            )
            for (section in page.sections) {
                for (item in section.items) {
                    if (item.kind == YtFeedItem.KIND_VIDEO) {
                        out.add(item)
                    }
                }
            }
            val next = page.continuation
            if (next.isNullOrBlank()) break
            check(seenContinuations.add(next)) { "?ъ깮紐⑸줉 ?섏씠吏媛 諛섎났?섏뿀?듬땲??" }
            continuation = next
        }
        return out
    }

    private suspend fun handlePlaylistTracks(req: JsonObject): JsonObject {
        val playlistId = req["playlist_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        require(playlistId.isNotEmpty()) { "재생목록 ID가 필요합니다." }
        val page = engineManager.extractPlaylistDetail(
            url = "/playlist?list=$playlistId",
            continuation = req["continuation"]?.jsonPrimitive?.content,
        )
        return buildJsonObject {
            put("tracks", buildJsonArray {
                for (section in page.sections) for (item in section.items) {
                    if (item.kind == YtFeedItem.KIND_VIDEO) add(trackJson(item))
                }
            })
            page.continuation?.let { put("continuation", it) }
        }
    }

    private suspend fun handleCreatePlaylist(req: JsonObject): JsonObject {
        val rawTitle = (req["remote_title"] ?: req["title"])?.jsonPrimitive?.content?.trim().orEmpty()
        val remoteTitle = if (PlaylistRules.isReplicaPlaylist(rawTitle)) {
            rawTitle
        } else {
            PlaylistRules.toRemoteTitle(rawTitle) ?: throw IllegalArgumentException("?ъ깮紐⑸줉 ?대쫫??鍮꾩뼱 ?덉뒿?덈떎.")
        }
        val description = req["description"]?.jsonPrimitive?.content
        val videoIds = req["video_ids"]?.jsonArray?.mapNotNull { it.jsonPrimitive.content.takeIf { s -> s.isNotBlank() } }.orEmpty()
        val auth = (req["session"] ?: req["auth"]) as? JsonObject

        val playlistId = if (videoIds.isNotEmpty()) {
            engineManager.createPlaylist(remoteTitle, YtPlaylistTarget.PRIVATE, videoIds)
        } else {
            innertube.createEmptyPlaylist(remoteTitle, description, auth)
        }
        return buildJsonObject {
            put("playlist", buildJsonObject {
                put("id", playlistId)
                put("remote_title", remoteTitle)
                put("display_title", PlaylistRules.toDisplayTitle(remoteTitle))
                put("track_count", videoIds.size)
            })
        }
    }

    private suspend fun handleRenamePlaylist(req: JsonObject): JsonObject {
        val playlistId = req["playlist_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val newTitle = (req["new_remote_title"] ?: req["new_title"])?.jsonPrimitive?.content?.trim().orEmpty()
        require(newTitle.isNotBlank())
        val auth = (req["session"] ?: req["auth"]) as? JsonObject
        innertube.renamePlaylist(playlistId, newTitle, auth)
        return buildJsonObject { put("renamed", true) }
    }

    private suspend fun handleDeletePlaylist(req: JsonObject): JsonObject {
        val playlistId = req["playlist_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val auth = (req["session"] ?: req["auth"]) as? JsonObject
        innertube.deletePlaylist(playlistId, auth)
        return buildJsonObject { put("deleted", true) }
    }

    private suspend fun handleAddToPlaylist(req: JsonObject): JsonObject {
        val playlistId = req["playlist_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val videoId = req["video_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        engineManager.addToPlaylist(playlistId, videoId)
        return buildJsonObject { put("added", true) }
    }

    private suspend fun handleRemoveFromPlaylist(req: JsonObject): JsonObject {
        val playlistId = req["playlist_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val setVideoId = req["set_video_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val videoId = req["video_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val token = if (setVideoId.isNotEmpty()) {
            PlaylistRules.removeToken(playlistId, setVideoId)
        } else {
            fetchAllPlaylistItems(playlistId).firstOrNull { it.id == videoId }?.removeToken
                ?: throw IllegalStateException("??젣??怨≪쓽 ?좏겙??李얠? 紐삵뻽?듬땲??")
        }
        engineManager.removeFromPlaylist(token)
        return buildJsonObject { put("removed", true) }
    }

    private suspend fun handleSyncPlaylistTracks(req: JsonObject): JsonObject {
        val playlistId = req["playlist_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val desiredIds = req["video_ids"]?.jsonArray?.map { it.jsonPrimitive.content }.orEmpty()
        val auth = (req["session"] ?: req["auth"]) as? JsonObject

        return syncPlaylistTracks(playlistId, desiredIds, auth, fetchAllPlaylistItems(playlistId), req["new_remote_title"]?.jsonPrimitive?.content)
    }

    private suspend fun syncPlaylistTracks(
        playlistId: String,
        desiredIds: List<String>,
        auth: JsonObject?,
        current: List<YtFeedItem>,
        newTitle: String? = null,
    ): JsonObject {
        val desiredCounts = desiredIds.groupingBy { it }.eachCount()
        val unmatched = desiredCounts.toMutableMap()

        val removeActions = mutableListOf<JsonObject>()
        for (item in current) {
            val left = unmatched[item.id] ?: 0
            if (left > 0) {
                unmatched[item.id] = left - 1
            } else {
                val setId = requireNotNull(PlaylistRules.setVideoId(item.removeToken))
                removeActions.add(buildJsonObject {
                    put("action", "ACTION_REMOVE_VIDEO")
                    put("setVideoId", setId)
                })
            }
        }
        if (removeActions.isNotEmpty()) {
            innertube.editPlaylistActions(playlistId, JsonArray(removeActions), auth)
        }

        val existingCounts = current.groupingBy { it.id }.eachCount().toMutableMap()
        val addActions = mutableListOf<JsonObject>()
        for (vid in desiredIds) {
            val have = existingCounts[vid] ?: 0
            if (have > 0) {
                existingCounts[vid] = have - 1
            } else {
                addActions.add(buildJsonObject {
                    put("action", "ACTION_ADD_VIDEO")
                    put("addedVideoId", vid)
                })
            }
        }
        if (addActions.isNotEmpty()) {
            innertube.editPlaylistActions(playlistId, JsonArray(addActions), auth)
        }

        var items = if (addActions.isEmpty() && removeActions.isEmpty()) current else {
            awaitPlaylistUpdate(playlistId) { items -> items.groupingBy { it.id }.eachCount() == desiredCounts }
        }
        if (items.map { it.id } != desiredIds) {
            val moves = PlaylistRules.movesAfter(items.map { it.id }, desiredIds).map { (entry, previous) ->
                buildJsonObject {
                    put("action", "ACTION_MOVE_VIDEO_AFTER")
                    put("setVideoId", requireNotNull(PlaylistRules.setVideoId(items[entry].removeToken)))
                    put("movedSetVideoIdPredecessor", requireNotNull(PlaylistRules.setVideoId(items[previous].removeToken)))
                }
            }
            for (batch in moves.chunked(50)) {
                innertube.editPlaylistActions(playlistId, JsonArray(batch), auth)
            }
            items = awaitPlaylistUpdate(playlistId) { items -> items.map { it.id } == desiredIds }
            check(items.map { it.id } == desiredIds) { "원격 음악 재생목록의 곡 순서를 확인할 수 없습니다." }
        }
        newTitle?.takeIf { it.isNotBlank() }?.let {
            innertube.renamePlaylist(playlistId, it, auth)
        }
        return buildJsonObject {
            put("synced", true)
            put("tracks", JsonArray(items.map { trackJson(it) }))
        }
    }

    private suspend fun awaitPlaylistUpdate(
        playlistId: String,
        matches: (List<YtFeedItem>) -> Boolean,
    ): List<YtFeedItem> {
        var items = fetchAllPlaylistItems(playlistId)
        for (waitMs in listOf(300L, 800L)) {
            if (matches(items)) break
            delay(waitMs)
            items = fetchAllPlaylistItems(playlistId)
        }
        return items
    }

    private suspend fun handleDownloadTrack(req: JsonObject): JsonObject {
        val storageDir = File(req["storage_dir"]?.jsonPrimitive?.content?.trim().orEmpty())
        val trackObj = req["track"]?.jsonObject ?: throw IllegalArgumentException("track ?뺣낫媛 ?놁뒿?덈떎.")
        val videoId = trackObj["video_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        val title = trackObj["title"]?.jsonPrimitive?.content?.trim().orEmpty().ifEmpty { videoId }
        val artist = trackObj["artist"]?.jsonPrimitive?.content?.trim().orEmpty()
        val duration = trackObj["duration"]?.jsonPrimitive?.content?.trim().orEmpty()
        val thumbnail = trackObj["thumbnail"]?.jsonPrimitive?.content?.trim().orEmpty()
        val preferredFormat = (req["format"] ?: req["preferred_format"])?.jsonPrimitive?.content?.lowercase() ?: "opus"

        if (videoId.isEmpty()) throw IllegalArgumentException("video_id媛 鍮꾩뼱 ?덉뒿?덈떎.")
        storageDir.mkdirs()
        val metaDir = File(storageDir, ".meta").apply { mkdirs() }
        File(storageDir, ".nomedia").apply { if (!exists()) createNewFile() }

        val job = currentCoroutineContext()[Job]
        if (job != null) activeDownloads[videoId] = job
        trackProgress[videoId] = 0L to 0L

        val temporaryFiles = mutableListOf<File>()
        try {
            val resolved = playerMutex.withLock {
                val player = ensurePlayerEngine()
                player.preload(videoId)
                val playerResp = player.cachedPlayerResponse(videoId).toString()
                val poToken = runCatching { player.mintContentPoToken(videoId) }.getOrNull()
                SabrSpecBuilder.resolve(videoId, playerResp, poToken)
            }

            val audioFormats = resolved.spec.formats.filter { it.mimeType.startsWith("audio/") }
            val chosen = selectAudioFormat(audioFormats, preferredFormat)
                ?: throw IllegalStateException("?ㅼ슫濡쒕뱶 媛?ν븳 ?ㅻ뵒???ㅽ듃由쇱쓣 李얠? 紐삵뻽?듬땲??")

            val isOpusStream = chosen.mimeType.contains("webm") || chosen.mimeType.contains("opus")
            val ff = ffmpeg
            val ext = when {
                isOpusStream && ff != null -> "opus"
                isOpusStream -> "webm"
                else -> "m4a"
            }
            val baseName = PlaylistRules.sanitizeFileName(title, videoId)
            var finalFile = File(storageDir, "$baseName.$ext")
            var suffix = 2
            while (finalFile.exists() && !matchesMetaFile(metaDir, videoId, finalFile)) {
                finalFile = File(storageDir, "$baseName ($suffix).$ext")
                suffix++
            }
            val rawExt = if (isOpusStream) "webm" else "m4a"
            val partFile = File(metaDir, "$videoId.${chosen.itag}.${System.nanoTime()}.$rawExt.part")

            temporaryFiles.add(partFile)
            val resolvedArtist = artist.ifEmpty { resolved.artist.orEmpty() }
            val readyFile = coroutineScope {
                val coverDeferred = if (ff != null && !isOpusStream && thumbnail.isNotBlank()) {
                    async(Dispatchers.IO) {
                        runCatching {
                            fetchThumbnail(thumbnail, cacheDirectory ?: metaDir, "${videoId}_sqsd")
                        }.getOrNull()
                    }
                } else null
                val downloadFile = LocalDownloadFile(partFile)
                try {
                    SabrSession().download(
                        client = httpClient,
                        userAgent = resolved.spec.userAgent ?: YOUTUBE_USER_AGENT,
                        spec = resolved.spec,
                        audio = SabrTrack(chosen, downloadFile),
                        progress = SabrProgress { audioDone, audioLen, _, _ ->
                            trackProgress[videoId] = audioDone to audioLen
                        },
                    )
                } finally {
                    downloadFile.close()
                }

                if (ff != null) {
                    val muxedFile = File(metaDir, "$videoId.${System.nanoTime()}.$ext.mux")
                    temporaryFiles.add(muxedFile)
                    val metadata = buildList {
                        add("title" to title)
                        if (resolvedArtist.isNotEmpty()) add("artist" to resolvedArtist)
                    }
                    val coverPath = coverDeferred?.await()
                    try {
                        muxSlots.withPermit {
                            currentCoroutineContext().ensureActive()
                            if (isOpusStream) {
                                ff.toOpus(partFile.absolutePath, muxedFile.absolutePath, metadata)
                            } else {
                                try {
                                    ff.toM4a(
                                        input = partFile.absolutePath,
                                        output = muxedFile.absolutePath,
                                        cover = coverPath,
                                        metadata = metadata,
                                    )
                                } catch (cancelled: CancellationException) {
                                    throw cancelled
                                } catch (_: Exception) {
                                    muxedFile.delete()
                                    ff.toM4a(
                                        input = partFile.absolutePath,
                                        output = muxedFile.absolutePath,
                                        cover = null,
                                        metadata = metadata,
                                    )
                                }
                            }
                        }
                        partFile.delete()
                        muxedFile
                    } catch (t: Throwable) {
                        muxedFile.delete()
                        partFile.delete()
                        throw t
                    }
                } else {
                    partFile
                }
            }

            currentCoroutineContext().ensureActive()
            if (finalFile.exists()) finalFile.delete()
            if (!readyFile.renameTo(finalFile)) {
                readyFile.copyTo(finalFile, overwrite = true)
                readyFile.delete()
            }

            val metaObj = buildJsonObject {
                put("video_id", videoId)
                put("title", title)
                put("artist", resolvedArtist)
                put("duration", duration)
                put("thumbnail", thumbnail)
                put("file_path", finalFile.absolutePath)
                put("file_name", finalFile.name)
                put("bytes", finalFile.length())
                put("downloaded_at_ms", System.currentTimeMillis())
                cacheDirectory?.let { File(it, "thumbnails/${videoId}_sqsd.jpg") }
                    ?.takeIf { it.isFile }?.let { put("cover_path", it.absolutePath) }
            }
            catalog(storageDir).put(videoId, metaObj)

            return buildJsonObject { put("downloaded", metaObj) }
        } finally {
            temporaryFiles.forEach { it.delete() }
            if (job != null && activeDownloads.remove(videoId, job)) trackProgress.remove(videoId)
        }
    }

    private fun selectAudioFormat(formats: List<AdaptiveFormat>, preferred: String): AdaptiveFormat? {
        if (formats.isEmpty()) return null
        val wantOpus = preferred == "opus"
        val primary = formats.filter {
            val isOpus = it.mimeType.contains("opus") || it.mimeType.contains("webm")
            if (wantOpus) isOpus else !isOpus
        }
        val pool = primary.ifEmpty { formats }
        val nonDrc = pool.filter { !it.isDrc }.ifEmpty { pool }
        return nonDrc.maxByOrNull { it.clen }
    }

    private fun matchesMetaFile(metaDir: File, videoId: String, candidate: File): Boolean {
        val meta = File(metaDir, "$videoId.json")
        if (!meta.isFile) return false
        return runCatching {
            val obj = json.parseToJsonElement(meta.readText(Charsets.UTF_8)).jsonObject
            obj["file_path"]?.jsonPrimitive?.content == candidate.absolutePath
        }.getOrDefault(false)
    }

    private fun handleListDownloaded(req: JsonObject): JsonObject {
        val directory = File(req["storage_dir"]?.jsonPrimitive?.content?.trim().orEmpty())
        return buildJsonObject {
            put("tracks", catalog(directory).list(req["reconcile"]?.jsonPrimitive?.boolean == true))
        }
    }

    private fun handleDeleteDownloaded(req: JsonObject): JsonObject {
        val directory = File(req["storage_dir"]?.jsonPrimitive?.content?.trim().orEmpty())
        val id = req["video_id"]?.jsonPrimitive?.content?.trim().orEmpty()
        catalog(directory).remove(id)
        return buildJsonObject { put("deleted", true) }
    }

    private fun handleStorageUsage(req: JsonObject): JsonObject {
        val storageDir = File(req["storage_dir"]?.jsonPrimitive?.content?.trim().orEmpty())
        var bytes = 0L
        var files = 0
        if (storageDir.isDirectory) {
            storageDir.walkTopDown().forEach { f ->
                if (f.isFile && f.name != ".nomedia") {
                    bytes += f.length()
                    if (!f.parentFile.name.equals(".meta")) files++
                }
            }
        }
        return buildJsonObject {
            put("bytes", bytes)
            put("files", files)
        }
    }

    private suspend fun handleCheckUpdate(req: JsonObject): JsonObject {
        val currentVersion = req["current_version"]?.jsonPrimitive?.content ?: coreVersion
        val result = updateAndLogs.checkLatestRelease(currentVersion)
        return buildJsonObject { put("update", result) }
    }

    private suspend fun handleDownloadUpdate(req: JsonObject): JsonObject {
        val url = req["asset_url"]?.jsonPrimitive?.content.orEmpty()
        val sha = req["sha256"]?.jsonPrimitive?.content
        val cacheDir = File(req["cache_dir"]?.jsonPrimitive?.content.orEmpty())
        val downloaded = updateAndLogs.downloadUpdateApk(url, sha, cacheDir)
        return buildJsonObject { put("downloaded", downloaded) }
    }

    private fun handleEnqueueErrorReport(req: JsonObject): JsonObject {
        val dataDir = File(req["data_dir"]?.jsonPrimitive?.content.orEmpty())
        val fp = req["fingerprint"]?.jsonPrimitive?.content.orEmpty()
        val title = req["title"]?.jsonPrimitive?.content.orEmpty()
        val body = req["body"]?.jsonPrimitive?.content.orEmpty()
        return updateAndLogs.enqueueErrorReport(dataDir, fp, title, body)
    }

    private fun handleListErrorReports(req: JsonObject): JsonObject {
        val dataDir = File(req["data_dir"]?.jsonPrimitive?.content.orEmpty())
        return buildJsonObject { put("reports", updateAndLogs.listErrorReports(dataDir)) }
    }

    private fun handleClearErrorReports(req: JsonObject): JsonObject {
        val dataDir = File(req["data_dir"]?.jsonPrimitive?.content.orEmpty())
        updateAndLogs.clearErrorReports(dataDir)
        return buildJsonObject { put("cleared", true) }
    }

    private fun trackJson(item: YtFeedItem): JsonObject = buildJsonObject {
        put("video_id", item.id)
        put("title", item.title)
        put("artist", item.channelTitle ?: item.subtitleLine1.orEmpty())
        put("duration", item.duration.orEmpty())
        put("thumbnail", item.thumbs.lastOrNull()?.url.orEmpty())
        put("is_live", item.live)
        PlaylistRules.setVideoId(item.removeToken)?.let { put("set_video_id", it) }
    }

    private class LocalDownloadFile(private val file: File) : DownloadFile {
        private var sink: BufferedSink? = null
        override fun length(): Long = if (file.exists()) file.length() else 0L
        override fun appendSink(): BufferedSink {
            sink?.close()
            return file.appendingSink().buffer().also { sink = it }
        }
        override fun close() {
            runCatching { sink?.close() }
            sink = null
        }
    }
}
