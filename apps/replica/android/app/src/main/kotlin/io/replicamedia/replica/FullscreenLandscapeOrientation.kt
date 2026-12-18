package io.replicamedia.replica

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.view.OrientationEventListener
import android.view.Surface

internal object FullscreenLandscapeOrientation {
    const val LARGE_SCREEN_MIN_SW_DP = 600
    private const val HALF_BAND_DEGREES = 35

    fun isLargeScreen(smallestScreenWidthDp: Int): Boolean =
        smallestScreenWidthDp >= LARGE_SCREEN_MIN_SW_DP

    fun defaultBrowseOrientation(smallestScreenWidthDp: Int): Int =
        if (isLargeScreen(smallestScreenWidthDp)) {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        } else {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        }

    fun currentOrientationForRotation(displayRotation: Int, configOrientation: Int): Int? {
        val naturalLandscape = isNaturalLandscape(displayRotation, configOrientation)
        return when (configOrientation) {
            Configuration.ORIENTATION_LANDSCAPE -> initialOrientation(displayRotation, configOrientation)
            Configuration.ORIENTATION_PORTRAIT -> {
                val isReversePortrait = if (naturalLandscape) {
                    displayRotation == Surface.ROTATION_270
                } else {
                    displayRotation == Surface.ROTATION_180
                }
                if (isReversePortrait) {
                    ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT
                } else {
                    ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
                }
            }
            else -> null
        }
    }

    fun isNaturalLandscape(displayRotation: Int, configOrientation: Int): Boolean =
        when (displayRotation) {
            Surface.ROTATION_0, Surface.ROTATION_180 ->
                configOrientation == Configuration.ORIENTATION_LANDSCAPE
            Surface.ROTATION_90, Surface.ROTATION_270 ->
                configOrientation == Configuration.ORIENTATION_PORTRAIT
            else -> false
        }

    fun initialOrientation(displayRotation: Int, configOrientation: Int): Int {
        val naturalLandscape = isNaturalLandscape(displayRotation, configOrientation)
        val isReverseLandscape = if (naturalLandscape) {
            displayRotation == Surface.ROTATION_180
        } else {
            displayRotation == Surface.ROTATION_270
        }
        return if (isReverseLandscape) {
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE
        } else {
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
        }
    }

    fun resolveFromSensor(sensorDegrees: Int, naturalLandscape: Boolean): Int? {
        if (sensorDegrees == OrientationEventListener.ORIENTATION_UNKNOWN || sensorDegrees < 0) {
            return null
        }
        val normalized = ((sensorDegrees % 360) + 360) % 360
        return if (naturalLandscape) {
            when {
                normalized >= 360 - HALF_BAND_DEGREES || normalized <= HALF_BAND_DEGREES ->
                    ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
                normalized in (180 - HALF_BAND_DEGREES)..(180 + HALF_BAND_DEGREES) ->
                    ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE
                else -> null
            }
        } else {
            when (normalized) {
                in (270 - HALF_BAND_DEGREES)..(270 + HALF_BAND_DEGREES) ->
                    ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
                in (90 - HALF_BAND_DEGREES)..(90 + HALF_BAND_DEGREES) ->
                    ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE
                else -> null
            }
        }
    }

    fun resolvePortraitFromSensor(sensorDegrees: Int, naturalLandscape: Boolean): Int? {
        if (sensorDegrees == OrientationEventListener.ORIENTATION_UNKNOWN || sensorDegrees < 0) {
            return null
        }
        val normalized = ((sensorDegrees % 360) + 360) % 360
        return if (naturalLandscape) {
            when (normalized) {
                in (270 - HALF_BAND_DEGREES)..(270 + HALF_BAND_DEGREES) ->
                    ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
                in (90 - HALF_BAND_DEGREES)..(90 + HALF_BAND_DEGREES) ->
                    ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT
                else -> null
            }
        } else {
            when {
                normalized >= 360 - HALF_BAND_DEGREES || normalized <= HALF_BAND_DEGREES ->
                    ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
                normalized in (180 - HALF_BAND_DEGREES)..(180 + HALF_BAND_DEGREES) ->
                    ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT
                else -> null
            }
        }
    }

    fun resolveSameAxis180Flip(
        sensorDegrees: Int,
        displayRotation: Int,
        configOrientation: Int,
        allowPortraitFlip: Boolean,
    ): Int? {
        val naturalLandscape = isNaturalLandscape(displayRotation, configOrientation)
        val target = when (configOrientation) {
            Configuration.ORIENTATION_LANDSCAPE ->
                resolveFromSensor(sensorDegrees, naturalLandscape)
            Configuration.ORIENTATION_PORTRAIT ->
                if (allowPortraitFlip) {
                    resolvePortraitFromSensor(sensorDegrees, naturalLandscape)
                } else {
                    null
                }
            else -> null
        } ?: return null
        val current = currentOrientationForRotation(displayRotation, configOrientation)
        return if (target == current) null else target
    }
}
