package io.replicamedia.replica

import io.ymusic.player.VideoQualityState
import kotlin.math.min
import kotlin.math.roundToInt

internal object VideoQualityPolicy {
    const val AUTO = VideoQualityState.AUTO
    const val AUTO_RESOLUTION = "auto_resolution"
    private const val MAX_HEIGHT = 2160

    fun resolvePreferred(preferred: String, available: List<String>): String? {
        if (preferred == AUTO) return AUTO
        if (preferred in available) return preferred
        val targetHeight = VideoQualityState.heightForQuality(preferred) ?: return null
        val ranked = rankedQualities(available)
        if (ranked.isEmpty()) return null
        val descending = ranked.filter { it.second <= targetHeight }.maxByOrNull { it.second }
        return (descending ?: ranked.minByOrNull { it.second })?.first
    }

    fun resolveForViewport(
        widthDp: Int,
        heightDp: Int,
        density: Float,
        available: List<String>,
        videoAspect: Float = 16f / 9f,
    ): String? {
        if (widthDp <= 0 || heightDp <= 0) return null
        val ranked = rankedQualities(available)
        if (ranked.isEmpty()) return null
        val safeDensity = if (density.isFinite() && density > 0f) density else 1f
        val safeAspect = if (videoAspect.isFinite() && videoAspect > 0f) videoAspect else (16f / 9f)
        val boxW = widthDp * safeDensity
        val boxH = heightDp * safeDensity
        val renderedW: Float
        val renderedH: Float
        if (boxW / boxH > safeAspect) {
            renderedH = boxH
            renderedW = boxH * safeAspect
        } else {
            renderedW = boxW
            renderedH = boxW / safeAspect
        }
        val shortSidePx = min(renderedW, renderedH).roundToInt().coerceAtLeast(144)
        val bestFit = ranked
            .filter { it.second >= shortSidePx }
            .minByOrNull { it.second }
        return (bestFit ?: ranked.maxByOrNull { it.second })?.first
    }

    private fun rankedQualities(available: List<String>): List<Pair<String, Int>> =
        available.mapNotNull { id ->
            if (id == AUTO || id == VideoQualityState.AUDIO_ONLY) return@mapNotNull null
            val height = VideoQualityState.heightForQuality(id) ?: return@mapNotNull null
            if (height > MAX_HEIGHT) return@mapNotNull null
            id to height
        }
}
