package com.bookinghome.ultra.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/** Shared visual constants for the approved transparent-glass treatment. */
object GlassStyle {
    const val fillTopAlpha = 0.45f
    const val fillBottomAlpha = 0.30f
    const val borderAlpha = 0.15f
    const val heroOverlayTopAlpha = 0.10f
    const val heroOverlayAlpha = 0.20f
    const val backgroundBottomAlpha = 0.90f
    const val backgroundLeftAlpha = 0.45f
    const val GLOW_ALPHA = 0.60f

    val GLOW_COLOR = Color(0xFFDCE6F5)
    val borderWidth = 1.dp
    val fillTop = Color(0xFF0B1220).copy(alpha = fillTopAlpha)
    val fillBottom = Color(0xFF0B1220).copy(alpha = fillBottomAlpha)
    val border = Color.White.copy(alpha = borderAlpha)
    val heroOverlay = Color(0xFF0B1220).copy(alpha = heroOverlayAlpha)
    val navy = Color(0xFF0B1220)
    val selected = GLOW_COLOR
    val panelFill = Color(0xFF0B1220).copy(alpha = 0.35f)
    val panelBorder = Color.White.copy(alpha = 0.15f)
    val selectedFill = Color(0xFF0B1220).copy(alpha = 0.35f)
    val selectedBorder = Color.White.copy(alpha = 0.15f)
    val actionFocusedFill = Color.White.copy(alpha = 0.18f)
    val ratingGold = Color(0xFFF5A623)
    val serviceBlue = Color(0xFF5B9BF5)
}
