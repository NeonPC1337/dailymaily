package at.dailymaily.app.ui

import at.dailymaily.app.FakeApi
import at.dailymaily.app.data.InMemorySessionStore
import at.dailymaily.app.ui.today.TodayViewModel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class TodayViewModelTest {
    @Before fun setUp() = Dispatchers.setMain(UnconfinedTestDispatcher())
    @After fun tearDown() = Dispatchers.resetMain()

    @Test fun typingDeselectsOption_andLimitsTo40() = runTest {
        val vm = TodayViewModel(FakeApi(), InMemorySessionStore(), tick = false)
        vm.select("Grau")
        assertEquals("Grau", vm.state.value.selected)
        vm.onTyped("L")
        assertNull(vm.state.value.selected)
        vm.onTyped("x".repeat(60))
        assertEquals(40, vm.state.value.typed.length)
    }

    @Test fun guestSubmit_savesGuest_andShowsResults() = runTest {
        val api = FakeApi()
        val session = InMemorySessionStore()
        val vm = TodayViewModel(api, session, tick = false)
        assertFalse(vm.state.value.today!!.answered)
        vm.select("Grau")
        assertFalse(vm.canSubmit(loggedIn = false))
        vm.onGuestName("Peter87"); vm.onGuestCity("Wien")
        assertTrue(vm.canSubmit(loggedIn = false))
        vm.submit(loggedIn = false)
        assertEquals(Triple("Grau", "Peter87", "Wien"), api.answers.single())
        assertEquals("Peter87", session.guestName())
        val s = vm.state.value
        assertTrue(s.today!!.answered)
        assertEquals("Wien", s.cityQuery) // Stadt-Abfrage mit eigener Stadt vorausgefüllt
        assertFalse(vm.canSubmit(loggedIn = false))
    }

    @Test fun cityLookup_requiresTwoChars() = runTest {
        val vm = TodayViewModel(FakeApi(), InMemorySessionStore(), tick = false)
        vm.onCityQuery("G"); vm.lookupCity()
        assertEquals("Bitte gib eine Stadt ein.", vm.state.value.cityError)
        vm.onCityQuery("Graz"); vm.lookupCity()
        assertEquals(2, vm.state.value.cityResult!!.same)
    }
}
