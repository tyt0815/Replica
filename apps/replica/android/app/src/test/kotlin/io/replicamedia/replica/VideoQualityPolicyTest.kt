package io.replicamedia.replica

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

class VideoQualityPolicyTest {
    private val sampleQualities = listOf(
        "tiny",
        "small",
        "medium",
        "large",
        "hd720",
        "hd1080",
        "hd1440",
        "hd2160",
    )

    @Test
    fun resolvesViewportToOptimalQualityWithoutUpscaling() {
        assertEquals(
            "hd720",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 360,
                heightDp = 202,
                density = 3.0f,
                available = sampleQualities,
            ),
        )
        assertEquals(
            "hd1080",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 800,
                heightDp = 360,
                density = 3.0f,
                available = sampleQualities,
            ),
        )
        assertEquals(
            "hd1440",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 800,
                heightDp = 480,
                density = 3.0f,
                available = sampleQualities,
            ),
        )
        assertEquals(
            "hd1440",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 700,
                heightDp = 650,
                density = 3.0f,
                available = sampleQualities,
                videoAspect = 16f / 9f,
            ),
        )
        assertEquals(
            "hd1080",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 360,
                heightDp = 740,
                density = 3.0f,
                available = sampleQualities,
                videoAspect = 9f / 16f,
            ),
        )
        assertEquals(
            "medium",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 160,
                heightDp = 90,
                density = 3.0f,
                available = sampleQualities,
            ),
        )
    }

    @Test
    fun capsToHighestAvailableWhenViewportExceedsMaxOption() {
        assertEquals(
            "hd1080",
            VideoQualityPolicy.resolveForViewport(
                widthDp = 900,
                heightDp = 600,
                density = 3.0f,
                available = listOf("medium", "hd720", "hd1080"),
            ),
        )
        assertNull(
            VideoQualityPolicy.resolveForViewport(
                widthDp = 0,
                heightDp = 200,
                density = 3.0f,
                available = sampleQualities,
            ),
        )
    }

    @Test
    fun resolvesPreferredQualityWithFallback() {
        assertEquals(
            "auto",
            VideoQualityPolicy.resolvePreferred("auto", sampleQualities),
        )
        assertEquals(
            "hd720",
            VideoQualityPolicy.resolvePreferred("hd1080", listOf("medium", "hd720")),
        )
    }
}
