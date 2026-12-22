package com.bookinghome.ultra

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.focusGroup
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.Row
import androidx.compose.ui.Modifier
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.focusRestorer
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.input.key.Key
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.withFrameNanos
import kotlinx.coroutines.delay
import org.junit.Rule
import org.junit.Test

@OptIn(ExperimentalComposeUiApi::class, ExperimentalFoundationApi::class, ExperimentalTestApi::class)
class ComposeFocusGroupTest {
    @get:Rule val composeRule = createComposeRule()

    @Test
    fun focusGroupMovesWithDpadAndRestoresChild() {
        val first = FocusRequester()
        composeRule.setContent {
            val inputModeManager = LocalInputModeManager.current
            LaunchedEffect(Unit) {
                inputModeManager.requestInputMode(InputMode.Keyboard)
                repeat(3) { attempt ->
                    withFrameNanos { }
                    if (runCatching { first.requestFocus(); true }.getOrDefault(false)) return@LaunchedEffect
                    if (attempt < 2) delay(50)
                }
            }
            Row(Modifier.focusRestorer { first }.focusGroup()) {
                androidx.compose.material3.Text("One", Modifier.focusRequester(first).focusable().testTag("focus_one"))
                androidx.compose.material3.Text("Two", Modifier.focusable().testTag("focus_two"))
            }
        }
        composeRule.onNodeWithTag("focus_one").assertIsFocused()
        composeRule.onNodeWithTag("focus_one").performKeyInput { pressKey(Key.DirectionRight) }
        composeRule.onNodeWithTag("focus_two").assertIsFocused()
        composeRule.onNodeWithTag("focus_two").performKeyInput { pressKey(Key.DirectionLeft) }
        composeRule.onNodeWithTag("focus_one").assertIsFocused()
    }
}
