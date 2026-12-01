package io.replicamedia.replica.backend

import io.ymusic.dynamicengine.yt.YtChip
import io.ymusic.dynamicengine.yt.YtComment
import io.ymusic.dynamicengine.yt.YtCommentPage
import io.ymusic.dynamicengine.yt.YtFactoid
import io.ymusic.dynamicengine.yt.YtThumb
import io.ymusic.dynamicengine.yt.YtVideoDetails
import kotlinx.serialization.json.boolean
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class VideoWatchDataTest {
    @Test
    fun preservesDescriptionFactsAndSubscriberTextWithChapterSeekTargets() {
        val description = "#게임\n[타임라인]\n0:00 인트로\n0:21 첫 번째\n1:02:03 마지막\n12:99 잘못된 시간"
        val result = VideoWatchData.details(YtVideoDetails(
            title = "영상 제목",
            channelTitle = "채널",
            subscribers = "15.8만",
            description = description,
            factoids = listOf(YtFactoid("135,663", "조회수"), YtFactoid("2026년 8월 24일", "게시일")),
            rateTokens = mapOf("LIKE" to "like-token"),
        ))
        assertEquals(description, result.getValue("description").jsonPrimitive.content)
        assertEquals("15.8만", result.getValue("subscribers").jsonPrimitive.content)
        assertEquals("135,663", result.getValue("facts").jsonArray[0].jsonObject.getValue("value").jsonPrimitive.content)
        assertEquals(listOf(0L, 21000L, 3723000L), result.getValue("chapters").jsonArray.map { it.jsonObject.getValue("start_ms").jsonPrimitive.long })
        assertEquals("마지막", result.getValue("chapters").jsonArray.last().jsonObject.getValue("title").jsonPrimitive.content)
        assertEquals("like-token", result.getValue("rate_tokens").jsonObject.getValue("LIKE").jsonPrimitive.content)
    }

    @Test
    fun preservesThreadIdentitySortAndEveryAvailableCommentAction() {
        val comment = YtComment(
            id = "thread-id",
            text = "0:21 여기부터 보세요",
            author = "@author",
            authorThumbs = listOf(YtThumb("small"), YtThumb("large")),
            authorChannelUrl = "/channel/UCauthor",
            published = "3개월 전",
            likes = "153",
            likesLiked = "154",
            liked = true,
            likeToken = "like",
            unlikeToken = "unlike",
            dislikeToken = "dislike",
            undislikeToken = "undislike",
            deleteToken = "delete",
            editToken = "edit",
            replyToken = "reply",
            replyPlaceholder = "답글 추가",
            replyCount = "6",
            repliesContinuation = "thread-replies",
            pinned = "@author님이 고정함",
            hearted = true,
            byCreator = true,
            verified = true,
        )
        val page = VideoWatchData.comments(YtCommentPage(
            countText = "99",
            sort = listOf(YtChip("인기순", "top", selected = true), YtChip("최신순", "new")),
            composerPlaceholder = "댓글 올리기...",
            createToken = "create",
            comments = listOf(comment),
            continuation = "next",
        ))
        assertEquals("create", page.getValue("create_token").jsonPrimitive.content)
        assertEquals("new", page.getValue("sort").jsonArray[1].jsonObject.getValue("token").jsonPrimitive.content)
        val item = page.getValue("comments").jsonArray.single().jsonObject
        assertEquals("thread-id", item.getValue("id").jsonPrimitive.content)
        assertEquals("large", item.getValue("avatar").jsonPrimitive.content)
        assertEquals("thread-replies", item.getValue("replies_continuation").jsonPrimitive.content)
        assertEquals("6", item.getValue("reply_count").jsonPrimitive.content)
        assertEquals("0:21 여기부터 보세요", item.getValue("text").jsonPrimitive.content)
        assertTrue(item.getValue("liked").jsonPrimitive.boolean)
        assertTrue(item.getValue("by_creator").jsonPrimitive.boolean)
        assertEquals("edit", item.getValue("edit_token").jsonPrimitive.content)
        assertEquals("undislike", item.getValue("undislike_token").jsonPrimitive.content)
        assertEquals("@author님이 고정함", item.getValue("pinned").jsonPrimitive.content)
    }

    @Test
    fun doesNotInventActionsForSignedOutCommentsOrDescriptionChapters() {
        val item = VideoWatchData.comment(YtComment(id = "read-only", text = "댓글"))
        assertFalse(item.containsKey("like_token"))
        assertFalse(item.containsKey("reply_token"))
        assertFalse(item.getValue("liked").jsonPrimitive.boolean)
        assertEquals(emptyList(), VideoWatchData.chapters("설명 안의 0:21 링크는 별도의 챕터가 아닙니다."))
        assertEquals(listOf(0L to "첫 부분", 60000L to "두 번째"), VideoWatchData.chapters("1:00 두 번째\n0:00 첫 부분\n0:00 중복"))
    }
}
