package com.bookinghome.ultra.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/** Centralized dark-glass tokens for the Android TV guest UI. */
object GlassStyle {
    const val fillTopAlpha = 0.55f
    const val fillBottomAlpha = 0.55f
    const val borderAlpha = 0.14f
    const val heroOverlayTopAlpha = 0.10f
    const val heroOverlayAlpha = 0.55f
    const val backgroundBottomAlpha = 0.80f
    const val backgroundLeftAlpha = 0.40f
    const val GLOW_ALPHA = 0.60f

    const val panelAlpha = 0.55f
    const val whiteOverlayAlpha = 0.04f
    const val topHighlightAlpha = 0.18f
    const val cardPanelTopAlpha = 0.68f
    const val cardPanelBottomAlpha = 0.78f
    const val detailsPillAlpha = 0.70f
    const val menuSelectedAlpha = 0.16f
    const val menuFocusedAlpha = 0.24f

    val GLOW_COLOR = Color(0xFFDCE6F5)
    val glassWhite = Color(0xFFFFFFFF)
    val borderWidth = 1.dp
    val fillTop = Color(0xFF0B1220).copy(alpha = fillTopAlpha)
    val fillBottom = Color(0xFF0B1220).copy(alpha = fillBottomAlpha)
    val border = glassWhite.copy(alpha = borderAlpha)
    val heroOverlay = Color(0xFF0B1220).copy(alpha = heroOverlayAlpha)
    val navy = Color(0xFF0B1220)
    val selected = GLOW_COLOR
    val panelFill = navy.copy(alpha = panelAlpha)
    val panelBorder = glassWhite.copy(alpha = borderAlpha)
    val selectedFill = navy.copy(alpha = panelAlpha)
    val selectedBorder = glassWhite.copy(alpha = borderAlpha)
    val actionFocusedFill = glassWhite.copy(alpha = 0.24f)
    val ratingGold = TextColors.STAR
    val serviceBlue = TextColors.ICON
}
