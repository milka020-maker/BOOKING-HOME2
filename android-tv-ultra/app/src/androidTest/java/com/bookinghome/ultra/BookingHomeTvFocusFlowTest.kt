package com.bookinghome.ultra

import androidx.compose.ui.input.key.Key
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.pressKey
import org.junit.Rule
import org.junit.Test

class BookingHomeTvFocusFlowTest {
    @get:Rule val composeRule = createAndroidComposeRule<MainActivity>()

    private fun openHome() {
        composeRule.onNodeWithTag("welcome_continue").performKeyInput { pressKey(Key.Enter) }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("nav_0").assertIsFocused()
    }

    @Test
    fun menuDownEntersCardsAndUpReturnsToMenu() {
        openHome()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.DirectionUp) }
        composeRule.onNodeWithTag("nav_0").assertIsFocused()
    }

    @Test
    fun firstAndLastCardEdgesDoNotLoseFocus() {
        openHome()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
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
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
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
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput {
            keyDown(Key.DirectionCenter)
            advanceEventTime(700)
            keyUp(Key.DirectionCenter)
        }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
    }

    @Test
    fun backFromDetailsRestoresSelectedCard() {
        openHome()
        composeRule.onNodeWithTag("nav_0").performKeyInput { pressKey(Key.DirectionDown) }
        composeRule.onNodeWithTag("apartment_card_0").performKeyInput { pressKey(Key.Enter) }
        composeRule.onNodeWithTag("details_photo").assertIsFocused()
        composeRule.activity.onBackPressedDispatcher.onBackPressed()
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("apartment_card_0").assertIsFocused()
    }
}
