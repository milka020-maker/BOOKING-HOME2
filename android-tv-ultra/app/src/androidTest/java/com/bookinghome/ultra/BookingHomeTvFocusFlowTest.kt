package com.bookinghome.ultra

import androidx.compose.ui.input.key.Key
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.semantics.SemanticsProperties
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import kotlin.math.abs

@OptIn(ExperimentalTestApi::class)
class BookingHomeTvFocusFlowTest {
    @get:Rule val composeRule = createAndroidComposeRule<MainActivity>()

    private fun openHome() {
        composeRule.onNodeWithTag("welcome_continue").performKeyInput { pressKey(Key.Enter) }
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithTag("nav_0").fetchSemanticsNodes().isNotEmpty() &&
                composeRule.onAllNodesWithTag("apartment_card_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_0").assertIsFocused()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
    }

    @Test
    fun apartmentCatalogLoadingDoesNotStealInitialMenuFocus() {
        composeRule.onNodeWithTag("welcome_continue").performKeyInput { pressKey(Key.Enter) }
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithTag("nav_0").fetchSemanticsNodes().isNotEmpty() &&
                composeRule.onAllNodesWithTag("apartment_card_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_0").assertIsFocused()
    }

    @Test
    fun menuDownEntersCardsAndUpReturnsToMenu() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").assertIsFocused()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
    }

    @Test
    fun firstAndLastCardEdgesDoNotLoseFocus() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionLeft) }
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput {
            repeat(9) { pressKey(Key.DirectionRight) }
        }
        composeRule.onNodeWithTag("apartment_card_9").assertIsFocused()
        composeRule.onNodeWithTag("apartment_card_9").performKeyInput { pressKey(Key.DirectionRight) }
        composeRule.onNodeWithTag("apartment_card_9").assertIsFocused()
    }

    @Test
    fun dpadCenterEnterAndNumpadEnterActivateTheFocusedCard() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionCenter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.NumPadEnter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
    }

    @Test
    fun longDpadCenterUsesCombinedClickableLongAction() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput {
            keyDown(Key.DirectionCenter)
            advanceEventTime(700)
            keyUp(Key.DirectionCenter)
        }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
    }

    @Test
    fun servicesAndWeatherEnterFromTheirOwnMenuItems() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput {
            pressKey(Key.DirectionRight)
            pressKey(Key.Enter)
        }
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithTag("service_card_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_1").assertIsFocused()
        composeRule.onNodeWithTag("nav_1").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("service_card_0").assertIsFocused()
        composeRule.onNodeWithTag("service_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_1").assertIsFocused()
        composeRule.onNodeWithTag("nav_1").performKeyInput {
            pressKey(Key.DirectionRight)
            pressKey(Key.Enter)
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_2").assertIsFocused()
        composeRule.onNodeWithTag("nav_2").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("weather_city_0").assertIsFocused()
        composeRule.onNodeWithTag("weather_city_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_2").assertIsFocused()
    }

    @Test
    fun backFromServiceContentReturnsToMenuThenHome() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput {
            pressKey(Key.DirectionRight)
            pressKey(Key.Enter)
        }
        composeRule.onNodeWithTag("nav_1").assertIsFocused()
        composeRule.onNodeWithTag("nav_1").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("service_card_0").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.onNodeWithTag("nav_1").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_0").assertIsFocused()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
    }

    @Test
    fun accountFirstRowReturnsToActiveMenuItem() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput {
            pressKey(Key.DirectionRight)
            pressKey(Key.DirectionRight)
            pressKey(Key.DirectionRight)
            pressKey(Key.Enter)
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_3").assertIsFocused()
        composeRule.onNodeWithTag("nav_3").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("account_language_ru").assertIsFocused()
        composeRule.onNodeWithTag("account_language_ru").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_3").assertIsFocused()
    }

    @Test
    fun focusingMenuItemOpensItsSectionAfterTheSettleDelay() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionRight) }
        composeRule.waitUntil(timeoutMillis = 2_000) {
            composeRule.onAllNodesWithTag("service_card_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_1").assertIsFocused()
        composeRule.onNodeWithTag("nav_1").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("service_card_0").assertIsFocused()
    }

    @Test
    fun guestAccountCanOpenDebugLoginAndReturn() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput {
            repeat(3) { pressKey(Key.DirectionRight) }
            pressKey(Key.Enter)
        }
        composeRule.onNodeWithTag("nav_3").assertIsFocused()
        composeRule.onNodeWithTag("nav_3").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("account_language_ru").assertIsFocused()
        composeRule.onNodeWithTag("account_language_ru").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("account_sign_out").performKeyInput { pressKey(Key.Enter) }
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithTag("login_preset_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("login_preset_0").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("account_sign_out").assertIsFocused()
    }

    @Test
    fun rapidMenuMovementSettlesOnTheLastSelectedSection() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput {
            pressKey(Key.DirectionRight)
            pressKey(Key.DirectionRight)
        }
        composeRule.waitUntil(timeoutMillis = 2_000) {
            composeRule.onAllNodesWithTag("weather_city_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag("nav_2").assertIsFocused()
        composeRule.onNodeWithTag("nav_2").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_2").assertIsFocused()
        composeRule.onNodeWithTag("nav_2").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("weather_city_0").assertIsFocused()
        composeRule.onNodeWithTag("weather_city_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_2").assertIsFocused()
    }

    @Test
    fun debugOverlayCapturesFastRowAndMenuFocusMetrics() {
        openHome()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.Menu) }
        composeRule.waitUntil(timeoutMillis = 2_500) {
            val nodes = composeRule.onAllNodesWithTag("debug_focus_indicator").fetchSemanticsNodes()
            nodes.isNotEmpty() && nodes[0].config[SemanticsProperties.Text].joinToString { it.text }.contains("FPS=")
        }
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput {
            repeat(3) { pressKey(Key.DirectionRight) }
        }
        composeRule.waitForIdle()
        val rowMetrics = composeRule.onNodeWithTag("debug_focus_indicator")
            .fetchSemanticsNode().config[SemanticsProperties.Text].joinToString { it.text }
        println("TV_FOCUS_METRICS_ROW=$rowMetrics")
        assertTrue(rowMetrics.contains("AVG=") && rowMetrics.contains("MIN=") && rowMetrics.contains("JANK=") && rowMetrics.contains("FOCUS_MS="))

        composeRule.onNodeWithTag("apartment_card_3").performKeyInput {
            pressKey(Key.DirectionUp)
            pressKey(Key.DirectionRight)
            pressKey(Key.DirectionRight)
        }
        composeRule.waitUntil(timeoutMillis = 2_000) {
            composeRule.onAllNodesWithTag("weather_city_0").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
        val menuMetrics = composeRule.onNodeWithTag("debug_focus_indicator")
            .fetchSemanticsNode().config[SemanticsProperties.Text].joinToString { it.text }
        println("TV_FOCUS_METRICS_MENU=$menuMetrics")
        assertTrue(menuMetrics.contains("AVG=") && menuMetrics.contains("MIN=") && menuMetrics.contains("JANK=") && menuMetrics.contains("FOCUS_MS="))
    }

    @Test
    fun changingLanguageKeepsTheAccountSectionAndFocusStable() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").performKeyInput {
            repeat(3) { pressKey(Key.DirectionRight) }
            pressKey(Key.Enter)
        }
        composeRule.onNodeWithTag("nav_3").assertIsFocused()
        composeRule.onNodeWithTag("nav_3").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("account_language_ru").assertIsFocused()
        composeRule.onNodeWithTag("account_language_ru").performKeyInput {
            pressKey(Key.DirectionRight)
            pressKey(Key.Enter)
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("account_language_en").assertIsFocused()
    }

    @Test
    fun firstApartmentCardRemainsFullyVisibleInsideCarouselViewport() {
        openHome()
        val carousel = composeRule.onNodeWithTag("apartment_card_0")
            .fetchSemanticsNode().boundsInRoot
        assertTrue("First apartment card must have visible left padding", carousel.left > 0f)
        assertTrue("First apartment card must fit inside the viewport", carousel.right < composeRule.onRoot().fetchSemanticsNode().boundsInRoot.right)
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionRight) }
        composeRule.onNodeWithTag("apartment_card_1").assertIsFocused()
        composeRule.onNodeWithTag("apartment_card_1").performKeyInput { pressKey(Key.DirectionLeft) }
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
        val restored = composeRule.onNodeWithTag("apartment_card_0")
            .fetchSemanticsNode().boundsInRoot
        assertTrue("Returning to item 0 must preserve its start padding", restored.left > 0f)
    }

    @Test
    fun detailsVariantAPlacesPhotoOnLeftAndInfoPanelOnRight() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        val photo = composeRule.onNodeWithTag("details_photo").fetchSemanticsNode().boundsInRoot
        val info = composeRule.onNodeWithTag("details_info").fetchSemanticsNode().boundsInRoot
        assertTrue("Details A photo must be left of the information panel", photo.right < info.left)
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
    }

    @Test
    fun backFromDetailsRestoresSelectedCard() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
    }
    @Test
    fun detailsInfoPanelUsesDpadToScrollAndReturnsToPhotoAtTop() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        composeRule.onNodeWithTag("details_photo").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("details_info").assertIsFocused()
        composeRule.onNodeWithTag("details_info").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("details_info").assertIsFocused()
        repeat(6) {
            composeRule.onNodeWithTag("details_info").performKeyInput { pressKey(Key.DirectionUp) }
            composeRule.waitForIdle()
        }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
    }

    @Test
    fun apartmentDetailsPhotoAndInformationPanelNavigateVertically() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
        composeRule.onNodeWithTag("details_photo").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("details_info").assertIsFocused()
        composeRule.onNodeWithTag("details_info").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
    }

    @Test
    fun upFromDetailsPhotoReturnsToTheSameApartmentCard() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
        composeRule.onNodeWithTag("details_photo").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
    }

    @Test
    fun topMenuIsCenteredAndLogoDoesNotOverlapIt() {
        openHome()
        val root = composeRule.onRoot().fetchSemanticsNode().boundsInRoot
        val menu = composeRule.onNodeWithTag("main_navigation").fetchSemanticsNode().boundsInRoot
        val logo = composeRule.onNodeWithTag("booking_home_logo").fetchSemanticsNode().boundsInRoot
        assertTrue("Navigation menu must be centered on the screen", abs(menu.center.x - root.center.x) < 2f)
        assertTrue("Logo must remain left of the menu without overlap", logo.right < menu.left)
        assertTrue("Logo must begin 40dp from the screen edge", abs(logo.left / root.width - (40f / 1280f)) < 0.01f)
    }

    @Test
    fun detailsLayoutUsesApprovedScreenProportions() {
        openHome()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        val root = composeRule.onRoot().fetchSemanticsNode().boundsInRoot
        val photo = composeRule.onNodeWithTag("details_photo").fetchSemanticsNode().boundsInRoot
        val info = composeRule.onNodeWithTag("details_info").fetchSemanticsNode().boundsInRoot
        assertTrue("Photo panel must occupy approximately 46% of screen width", abs(photo.width / root.width - 0.46f) < 0.02f)
        assertTrue("Information panel must occupy approximately 40% of screen width", abs(info.width / root.width - 0.40f) < 0.02f)
        assertTrue("Details panels must occupy 65% of screen height", abs(photo.height / root.height - 0.65f) < 0.02f)
        assertTrue("The information panel must remain to the right of the photo", photo.right < info.left)
    }

}
