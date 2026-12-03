package com.convx.music.ui.screens.equalizer

import com.convx.music.eq.data.SavedEQProfile

/**
 * UI State for EQ Screen
 */
data class EQState(
    val profiles: List<SavedEQProfile> = emptyList(),
    val activeProfileId: String? = null,
    val volumeBoostDb: Float = 0f,
    val importStatus: String? = null,
    val error: String? = null
)