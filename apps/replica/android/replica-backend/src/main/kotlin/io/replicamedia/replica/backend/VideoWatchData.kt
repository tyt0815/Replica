package io.replicamedia.replica.backend

import io.ymusic.dynamicengine.yt.YtComment
import io.ymusic.dynamicengine.yt.YtCommentPage
import io.ymusic.dynamicengine.yt.YtVideoDetails
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

internal object VideoWatchData {
    fun details(details: YtVideoDetails): JsonObject = buildJsonObject {
        details.title?.let { put("title", it) }
        details.channelTitle?.let { put("channel_title", it) }
        details.channelUrl?.let { put("channel_url", it) }
        details.channelThumbs.lastOrNull()?.let { put("avatar", it.url) }
        details.subscribers?.let { put("subscribers", it) }
        details.likeCount?.let { put("like_count", it) }
        details.likeCountLiked?.let { put("like_count_liked", it) }
        put("like_status", details.likeStatus)
        put("rate_tokens", JsonObject(details.rateTokens.mapValues { JsonPrimitive(it.value) }))
        details.description?.let { put("description", it) }
        details.commentsCount?.let { put("comments_count", it) }
        details.commentsContinuation?.let { put("comments_continuation", it) }
        put("facts", buildJsonArray {
            for (fact in details.factoids) add(buildJsonObject {
                put("value", fact.value)
                put("label", fact.label)
            })
        })
        put("chapters", buildJsonArray {
            for ((startMs, title) in chapters(details.description.orEmpty())) add(buildJsonObject {
                put("start_ms", startMs)
                put("title", title)
            })
        })
    }

    fun comments(page: YtCommentPage): JsonObject = buildJsonObject {
        page.countText?.let { put("count", it) }
        page.continuation?.let { put("continuation", it) }
        page.composerPlaceholder?.let { put("composer_placeholder", it) }
        page.createToken?.let { put("create_token", it) }
        put("sort", buildJsonArray {
            for (chip in page.sort) add(buildJsonObject {
                put("title", chip.title)
                chip.token?.let { put("token", it) }
                put("selected", chip.selected)
            })
        })
        put("comments", buildJsonArray {
            for (entry in page.comments) add(comment(entry))
        })
    }

    fun comment(comment: YtComment): JsonObject = buildJsonObject {
        put("id", comment.id)
        put("text", comment.text)
        comment.author?.let { put("author", it) }
        comment.authorThumbs.lastOrNull()?.let { put("avatar", it.url) }
        comment.authorChannelUrl?.let { put("author_channel_url", it) }
        comment.published?.let { put("published", it) }
        comment.likes?.let { put("likes", it) }
        comment.likesLiked?.let { put("likes_liked", it) }
        put("liked", comment.liked)
        put("disliked", comment.disliked)
        comment.likeToken?.let { put("like_token", it) }
        comment.unlikeToken?.let { put("unlike_token", it) }
        comment.dislikeToken?.let { put("dislike_token", it) }
        comment.undislikeToken?.let { put("undislike_token", it) }
        comment.deleteToken?.let { put("delete_token", it) }
        comment.editToken?.let { put("edit_token", it) }
        comment.replyToken?.let { put("reply_token", it) }
        comment.replyPlaceholder?.let { put("reply_placeholder", it) }
        comment.replyCount?.let { put("reply_count", it) }
        comment.repliesContinuation?.let { put("replies_continuation", it) }
        comment.pinned?.let { put("pinned", it) }
        put("hearted", comment.hearted)
        put("by_creator", comment.byCreator)
        put("verified", comment.verified)
    }

    fun chapters(description: String): List<Pair<Long, String>> =
        Regex("(?m)^\\s*\\[?((?:\\d{1,3}:)?\\d{1,2}:\\d{2})\\]?\\s+(?:[-–—|]\\s*)?(.+?)\\s*$")
            .findAll(description)
            .mapNotNull { match ->
                val parts = match.groupValues[1].split(':').map(String::toLong)
                if (parts.last() > 59 || (parts.size == 3 && parts[1] > 59)) null
                else parts.fold(0L) { total, part -> total * 60 + part } * 1000 to match.groupValues[2].trim()
            }
            .distinctBy { it.first }
            .sortedBy { it.first }
            .toList()
}
