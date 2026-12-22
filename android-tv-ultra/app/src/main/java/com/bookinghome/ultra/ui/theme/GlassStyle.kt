package com.bookinghome.ultra.ui.theme

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/** Fixed, pre-rendered dark matte-glass tokens for the Android TV UI. */
object GlassStyle {
    const val MATTE_LEVEL = 0.10f
    const val BACKGROUND_BLUR_RADIUS = 18f
    const val BACKGROUND_BRIGHTNESS = 0.85f
    const val STATIC_PANEL_OVERLAY_ALPHA = 0.10f
    const val NOISE_ALPHA = 0.025f
    const val CARD_GLASS_BLUR = true
    const val CARD_GLASS_BLUR_SELECTED = true
    const val GLASS_DEBUG = false
    const val SELECTED_CARD_BLUR_DISABLE_FPS = 0
    const val SELECTED_CARD_BLUR_FADE_MS = 0
    const val fillTopAlpha = 0.10f
    const val fillBottomAlpha = 0.10f
    const val borderAlpha = 0.12f
    const val heroOverlayTopAlpha = 0.10f
    const val heroOverlayAlpha = 0.42f
    const val backgroundBottomAlpha = 0.80f
    const val backgroundLeftAlpha = 0.40f
    const val GLOW_ALPHA = 0.55f
    const val panelAlpha = 0.10f
    const val whiteOverlayAlpha = 0f
    const val topHighlightAlpha = 0.10f
    const val cardPanelTopAlpha = 0.10f
    const val cardPanelBottomAlpha = 0.10f
    const val detailsPillAlpha = 0.70f
    const val menuSelectedAlpha = 0.16f
    const val menuFocusedAlpha = 0.16f

    val GLOW_COLOR = Color(0xFFB9C6D8)
    val glassWhite = TextColors.PRIMARY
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
