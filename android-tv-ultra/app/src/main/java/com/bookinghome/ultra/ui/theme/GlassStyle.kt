package com.bookinghome.ultra.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/** Shared visual constants for the approved transparent-glass treatment. */
object GlassStyle {
    const val blurAlpha = 0.55f
    const val fillTopAlpha = 0.10f
    const val fillBottomAlpha = 0.04f
    const val borderAlpha = 0.22f
    const val heroOverlayTopAlpha = 0.10f
    const val heroOverlayAlpha = 0.20f
    const val backgroundBottomAlpha = 0.90f
    const val backgroundLeftAlpha = 0.45f

    val borderWidth = 1.dp
    val fillTop = Color.White.copy(alpha = fillTopAlpha)
    val fillBottom = Color.White.copy(alpha = fillBottomAlpha)
    val border = Color.White.copy(alpha = borderAlpha)
    val heroOverlay = Color(0xFF0B1220).copy(alpha = heroOverlayAlpha)
    val navy = Color(0xFF0B1220)
    val selected = Color(0xFFFF8A50)
    val panelFill = Color.White.copy(alpha = 0.08f)
    val panelBorder = Color.White.copy(alpha = 0.16f)
    val selectedFill = Color.White.copy(alpha = 0.12f)
    val selectedBorder = Color.White.copy(alpha = 0.17f)
    val actionFocusedFill = Color.White.copy(alpha = 0.18f)
    val ratingGold = Color(0xFFF5A623)
    val serviceBlue = Color(0xFF5B9BF5)
}
