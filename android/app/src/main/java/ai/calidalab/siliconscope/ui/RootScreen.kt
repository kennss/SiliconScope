//
//  File:      RootScreen.kt
//  Created:   2027-01-01
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The app's pages side by side: the Fleet screen, then one page per machine. And the sheets over them.
//             Counterpart of RootView.swift.
//  Notes:     AllDay.kt has what happens while the screen is kept on.
//
package ai.calidalab.siliconscope.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.interaction.collectIsDraggedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.FleetModel
import ai.calidalab.siliconscope.Sheet
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp

/** Between the page and the sides of the display, or what the system has there. */
private val PageSide = 10.dp

@Composable
fun RootScreen(fleet: FleetModel) = DesignScale {
    val state by fleet.poller.state.collectAsState()
    val menus = remember { Menus() }
    val pages = listOf(FleetModel.FLEET_PAGE) + state.entries.map { it.pairingKey }
    val pager = rememberPagerState { pages.size }
    FollowPage(fleet, pager, pages)
    BackHandler(fleet.page != FleetModel.FLEET_PAGE) { fleet.page = FleetModel.FLEET_PAGE }
    val allDay = remember { AllDay() }
    RunAllDay(allDay, fleet.keepsScreenOn, fleet.page, fleet.sheet)
    val insets = WindowInsets.systemBars.union(WindowInsets.displayCutout)

    CompositionLocalProvider(LocalMenus provides menus, LocalAllDay provides allDay) {
        Box(Modifier.fillMaxSize().allDay(allDay).background(Palette.bg)) {
            MenuHost(menus) {
                HorizontalPager(pager, Modifier.fillMaxSize().offset(allDay.shift.x, allDay.shift.y), key = { pages[it] }) { index ->
                    Box(
                        Modifier.fillMaxSize().windowInsetsPadding(insets).padding(horizontal = PageSide).padding(bottom = bottomMargin(insets)),
                    ) {
                        val entry = state.entries.getOrNull(index - 1)
                        if (entry == null) FleetScreen(fleet, state) else MachineScreen(fleet, state, entry)
                    }
                }
            }
        }
        val close = { fleet.sheet = null }
        when (val sheet = fleet.sheet) {
            null -> {}
            is Sheet.Add -> key(sheet) { AddMachineSheet(fleet.poller, null, sheet.link, close) }
            is Sheet.Pair -> AddMachineSheet(fleet.poller, sheet.entry, null, close)
            is Sheet.Rename -> RenameMachineSheet(fleet.poller, sheet.entry, close)
            is Sheet.Detail -> TileDetailSheet(fleet, state, sheet.machine, sheet.kind, close)
        }
    }
}

/** What the system leaves free below may still be cut off by the display's rounded corners. */
@Composable
private fun bottomMargin(insets: WindowInsets): Dp = with(LocalDensity.current) {
    val direction = LocalLayoutDirection.current
    val side = minOf(insets.getLeft(this, direction), insets.getRight(this, direction)).toDp() + PageSide
    maxOf(6.dp, clearOfCorners(side, Radius.card) - insets.getBottom(this).toDp())
}

/**
 * Keeps the pager and the model's page in step. The model's page wins: the wanted machine is listed only a moment
 * after launch, and until then the Fleet screen is shown without forgetting it. Only a swipe changes what is wanted.
 */
@Composable
private fun FollowPage(fleet: FleetModel, pager: PagerState, pages: List<String>) {
    val latest by rememberUpdatedState(pages)
    val isDragged by pager.interactionSource.collectIsDraggedAsState()
    var swiped by remember { mutableStateOf(false) }
    if (isDragged) swiped = true
    LaunchedEffect(pager) {
        snapshotFlow { pager.settledPage to pager.isScrollInProgress }.collect { (page, isMoving) ->
            if (swiped && !isMoving) {
                swiped = false
                latest.getOrNull(page)?.let { fleet.page = it }
            }
        }
    }
    LaunchedEffect(fleet.page) { if (!swiped) pager.animateScrollToPage(latest.indexOf(fleet.page).coerceAtLeast(0)) }
    LaunchedEffect(pages) {
        val wanted = pages.indexOf(fleet.page).coerceAtLeast(0)
        if (!swiped && pager.currentPage != wanted) pager.scrollToPage(wanted)
    }
}
