package com.centaurlabs.est

import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType

/**
 * The house haptic vocabulary (`standards/haptics.md` §2) for EST on Android.
 * This is the only file that calls a platform haptic API. Screens play a
 * haptic by name: `GameHaptics.play(feedback, Haptic.On)`.
 */
enum class Haptic { On, Off, Success, Error }

object GameHaptics {
    fun play(feedback: HapticFeedback, haptic: Haptic) {
        feedback.performHapticFeedback(
            when (haptic) {
                Haptic.On -> HapticFeedbackType.ToggleOn
                Haptic.Off -> HapticFeedbackType.ToggleOff
                Haptic.Success -> HapticFeedbackType.Confirm
                Haptic.Error -> HapticFeedbackType.Reject
            },
        )
    }
}
