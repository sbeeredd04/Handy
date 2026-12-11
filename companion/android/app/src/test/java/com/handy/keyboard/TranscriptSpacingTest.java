package com.handy.keyboard;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

public final class TranscriptSpacingTest {
    @Test
    public void separatesConsecutiveDictationsAndSurroundingWords() {
        assertEquals(" two", TranscriptSpacing.between("one", "two", null));
        assertEquals(" two ", TranscriptSpacing.between("one", "two", "three"));
        assertEquals(" Good", TranscriptSpacing.between("done.", "Good", ""));
        assertEquals("Hello! ", TranscriptSpacing.between(null, "Hello!", "Next"));
    }

    @Test
    public void keepsExistingWhitespaceAndPunctuation() {
        assertEquals("two", TranscriptSpacing.between(" ", "two", "."));
        assertEquals("two", TranscriptSpacing.between("\n", "two", "\n"));
        assertEquals(", please", TranscriptSpacing.between("yes", ", please", "!"));
    }

    @Test
    public void preservesUnspacedScriptsAndUnavailableEditorContext() {
        assertEquals("字", TranscriptSpacing.between("漢", "字", "文"));
        assertEquals("です", TranscriptSpacing.between("本", "です", "か"));
        assertEquals("good", TranscriptSpacing.between(null, "good", null));
    }
}
