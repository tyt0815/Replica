package io.replicamedia.replica

import io.ymusic.player.VideoQualityState

internal object VideoQualityPolicy {
    const val AUTO = VideoQualityState.AUTO
    private const val LEGACY_AUTO_RESOLUTION = "auto_resolution"
    private const val MAX_HEIGHT = 2160

    fun normalize(id: String): String =
        if (id == LEGACY_AUTO_RESOLUTION) AUTO else id

    fun resolvePreferred(preferred: String, available: List<String>): String? {
        val normalized = normalize(preferred)
        if (normalized == AUTO) return AUTO
        if (normalized in available) return normalized
        val targetHeight = VideoQualityState.heightForQuality(normalized) ?: return null
        val ranked = rankedQualities(available)
        if (ranked.isEmpty()) return null
        val descending = ranked.filter { it.second <= targetHeight }.maxByOrNull { it.second }
        return (descending ?: ranked.minByOrNull { it.second })?.first
    }

    private fun rankedQualities(available: List<String>): List<Pair<String, Int>> =
        available.mapNotNull { id ->
            if (id == AUTO || id == VideoQualityState.AUDIO_ONLY) return@mapNotNull null
            val height = VideoQualityState.heightForQuality(id) ?: return@mapNotNull null
            if (height > MAX_HEIGHT) return@mapNotNull null
            id to height
        }
}
