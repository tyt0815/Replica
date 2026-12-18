package io.replicamedia.replica

import kotlin.test.Test
import kotlin.test.assertEquals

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
    fun resolvesPreferredQualityWithFallback() {
        assertEquals(
            "auto",
            VideoQualityPolicy.resolvePreferred("auto", sampleQualities),
        )
        assertEquals(
            "auto",
            VideoQualityPolicy.resolvePreferred("auto_resolution", sampleQualities),
        )
        assertEquals(
            "hd720",
            VideoQualityPolicy.resolvePreferred("hd1080", listOf("medium", "hd720")),
        )
    }

    @Test
    fun normalizesLegacyAutoResolutionToAuto() {
        assertEquals("auto", VideoQualityPolicy.normalize("auto_resolution"))
        assertEquals("hd1080", VideoQualityPolicy.normalize("hd1080"))
    }
}
