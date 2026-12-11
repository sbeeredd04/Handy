package com.handy.keyboard;

/** Adds a boundary space only where adjacent words would otherwise run together. */
final class TranscriptSpacing {
    private TranscriptSpacing() {}

    static String between(CharSequence before, String text, CharSequence after) {
        boolean prefix = needsSpace(before, text);
        boolean suffix = needsSpace(text, after);
        return (prefix ? " " : "") + text + (suffix ? " " : "");
    }

    private static boolean needsSpace(CharSequence left, CharSequence right) {
        if (left == null || right == null || left.length() == 0 || right.length() == 0) return false;
        int last = Character.codePointBefore(left, left.length());
        int first = Character.codePointAt(right, 0);
        if (!spacedWord(first)) return false;
        return spacedWord(last) || ".,!?;:".indexOf(last) >= 0;
    }

    private static boolean spacedWord(int codePoint) {
        if (!Character.isLetterOrDigit(codePoint)) return false;
        switch (Character.UnicodeScript.of(codePoint)) {
            case HAN:
            case HIRAGANA:
            case KATAKANA:
            case HANGUL:
            case THAI:
            case LAO:
            case KHMER:
            case MYANMAR:
                return false;
            default:
                return true;
        }
    }
}
