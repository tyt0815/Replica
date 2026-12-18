package io.replicamedia.replica

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.view.OrientationEventListener
import android.view.Surface
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class FullscreenLandscapeOrientationTest {
    @Test
    fun detectsNaturalOrientationFromRotationAndConfig() {
        assertFalse(
            FullscreenLandscapeOrientation.isNaturalLandscape(
                Surface.ROTATION_0,
                Configuration.ORIENTATION_PORTRAIT,
            ),
        )
        assertFalse(
            FullscreenLandscapeOrientation.isNaturalLandscape(
                Surface.ROTATION_90,
                Configuration.ORIENTATION_LANDSCAPE,
            ),
        )
        assertTrue(
            FullscreenLandscapeOrientation.isNaturalLandscape(
                Surface.ROTATION_0,
                Configuration.ORIENTATION_LANDSCAPE,
            ),
        )
        assertTrue(
            FullscreenLandscapeOrientation.isNaturalLandscape(
                Surface.ROTATION_90,
                Configuration.ORIENTATION_PORTRAIT,
            ),
        )
    }

    @Test
    fun selectsInitialLandscapeOrientationWithoutFlippingReverseLandscape() {
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.initialOrientation(
                Surface.ROTATION_0,
                Configuration.ORIENTATION_PORTRAIT,
            ),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.initialOrientation(
                Surface.ROTATION_90,
                Configuration.ORIENTATION_LANDSCAPE,
            ),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.initialOrientation(
                Surface.ROTATION_270,
                Configuration.ORIENTATION_LANDSCAPE,
            ),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.initialOrientation(
                Surface.ROTATION_180,
                Configuration.ORIENTATION_LANDSCAPE,
            ),
        )
    }

    @Test
    fun resolves180DegreeLandscapeFlipOnPortraitNaturalDevice() {
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(270, naturalLandscape = false),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(235, naturalLandscape = false),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(305, naturalLandscape = false),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(90, naturalLandscape = false),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(55, naturalLandscape = false),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(125, naturalLandscape = false),
        )
        assertNull(FullscreenLandscapeOrientation.resolveFromSensor(0, naturalLandscape = false))
        assertNull(FullscreenLandscapeOrientation.resolveFromSensor(180, naturalLandscape = false))
        assertNull(
            FullscreenLandscapeOrientation.resolveFromSensor(
                OrientationEventListener.ORIENTATION_UNKNOWN,
                naturalLandscape = false,
            ),
        )
    }

    @Test
    fun resolves180DegreeLandscapeFlipOnLandscapeNaturalDevice() {
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(0, naturalLandscape = true),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(340, naturalLandscape = true),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(20, naturalLandscape = true),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(180, naturalLandscape = true),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveFromSensor(150, naturalLandscape = true),
        )
        assertNull(FullscreenLandscapeOrientation.resolveFromSensor(90, naturalLandscape = true))
        assertNull(FullscreenLandscapeOrientation.resolveFromSensor(270, naturalLandscape = true))
    }

    @Test
    fun sameAxis180FlipAllowsPortraitOnlyOnLargeScreensAndBlocks90DegreeTurns() {
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 180,
                displayRotation = Surface.ROTATION_0,
                configOrientation = Configuration.ORIENTATION_PORTRAIT,
                allowPortraitFlip = false,
            ),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_PORTRAIT,
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 180,
                displayRotation = Surface.ROTATION_0,
                configOrientation = Configuration.ORIENTATION_PORTRAIT,
                allowPortraitFlip = true,
            ),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT,
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 0,
                displayRotation = Surface.ROTATION_180,
                configOrientation = Configuration.ORIENTATION_PORTRAIT,
                allowPortraitFlip = true,
            ),
        )
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 90,
                displayRotation = Surface.ROTATION_0,
                configOrientation = Configuration.ORIENTATION_PORTRAIT,
                allowPortraitFlip = true,
            ),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE,
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 90,
                displayRotation = Surface.ROTATION_90,
                configOrientation = Configuration.ORIENTATION_LANDSCAPE,
                allowPortraitFlip = false,
            ),
        )
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 0,
                displayRotation = Surface.ROTATION_90,
                configOrientation = Configuration.ORIENTATION_LANDSCAPE,
                allowPortraitFlip = false,
            ),
        )
    }

    @Test
    fun sameAxis180FlipIgnoresCurrentSettledOrientation() {
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 0,
                displayRotation = Surface.ROTATION_0,
                configOrientation = Configuration.ORIENTATION_PORTRAIT,
                allowPortraitFlip = true,
            ),
        )
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 180,
                displayRotation = Surface.ROTATION_180,
                configOrientation = Configuration.ORIENTATION_PORTRAIT,
                allowPortraitFlip = true,
            ),
        )
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 270,
                displayRotation = Surface.ROTATION_90,
                configOrientation = Configuration.ORIENTATION_LANDSCAPE,
                allowPortraitFlip = true,
            ),
        )
        assertNull(
            FullscreenLandscapeOrientation.resolveSameAxis180Flip(
                sensorDegrees = 90,
                displayRotation = Surface.ROTATION_270,
                configOrientation = Configuration.ORIENTATION_LANDSCAPE,
                allowPortraitFlip = true,
            ),
        )
    }

    @Test
    fun defaultBrowseOrientationRestrictsCompactScreensToPortrait() {
        assertFalse(FullscreenLandscapeOrientation.isLargeScreen(360))
        assertFalse(FullscreenLandscapeOrientation.isLargeScreen(599))
        assertTrue(FullscreenLandscapeOrientation.isLargeScreen(600))
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT,
            FullscreenLandscapeOrientation.defaultBrowseOrientation(411),
        )
        assertEquals(
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED,
            FullscreenLandscapeOrientation.defaultBrowseOrientation(600),
        )
    }
}
