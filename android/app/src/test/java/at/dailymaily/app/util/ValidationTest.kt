package at.dailymaily.app.util

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ValidationTest {
    @Test fun ownAnswer_max40_andCleaned() {
        val long = "x".repeat(55)
        assertEquals(40, Validation.limit(long, Validation.ANSWER_MAX).length)
        assertEquals("abc", Validation.clean("  <a>b\u0007c  ", 40).replace(" ", ""))
        assertFalse(Validation.isValidAnswer("   "))
        assertFalse(Validation.isValidAnswer("<>"))
        assertTrue(Validation.isValidAnswer("Grau"))
    }

    @Test fun typedAnswerWinsOverSelection() {
        assertEquals("Lila", Validation.effectiveAnswer(" Lila ", "Grau"))
        assertEquals("Grau", Validation.effectiveAnswer("   ", "Grau"))
        assertNull(Validation.effectiveAnswer("", null))
    }

    @Test fun guestNeedsNameAndCity() {
        assertFalse(Validation.canSubmit("", "Grau", false, "Pe", "Wien"))
        assertFalse(Validation.canSubmit("", "Grau", false, "Peter", "W"))
        assertTrue(Validation.canSubmit("", "Grau", false, "Peter", "Wien"))
        assertTrue(Validation.canSubmit("Lila", null, true, "", ""))
        assertFalse(Validation.canSubmit("", null, true, "", ""))
    }

    @Test fun usernameRules_likeServer() {
        assertTrue(Validation.isValidName("Peter_87.x-y"))
        assertFalse(Validation.isValidName("Pe"))
        assertFalse(Validation.isValidName("Peter Pan"))
        assertFalse(Validation.isValidName("Jürgen"))
        assertFalse(Validation.isValidName("a".repeat(21)))
        assertTrue(Validation.isValidPassword("123456"))
        assertFalse(Validation.isValidPassword("12345"))
    }

    @Test fun typedPreset_becomesPreset_likeIos() {
        assertEquals("Grau", Validation.effectiveAnswer("grau", null, listOf("Schwarz", "Grau")))
        assertEquals("Lila", Validation.effectiveAnswer("Lila", "Grau", listOf("Grau")))
    }

    @Test fun limit_doesNotCutEmoji() {
        val s = "x".repeat(39) + "😀"   // 39 + 2 UTF-16-Einheiten
        assertEquals("x".repeat(39), Validation.limit(s, 40))
        assertEquals(40, Validation.remaining(""))
    }
}
