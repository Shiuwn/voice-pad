package pad.voice;

// javac -d build/test android/src/pad/voice/Vocabulary.java android/tests/VocabularyTest.java
// java -ea -cp build/test pad.voice.VocabularyTest
public class VocabularyTest {
    public static void main(String[] args) {
        Vocabulary terms = new Vocabulary("  Cursor \r\n\n\u3000声键 \rCursor\u2028Nuxt JS\u2029");
        assert terms.lines.equals("Cursor\n声键\nNuxt JS");
        assert terms.prompt.equals("Cursor, 声键, Nuxt JS");
        assert terms.bytes == 23;
        assert terms.valid();
        assert new Vocabulary("\n  \n").prompt.isEmpty();
        assert new Vocabulary("词".repeat(66) + "ab").valid();
        assert !new Vocabulary("词".repeat(67)).valid();
        assert !new Vocabulary("x".repeat(198) + "\ny").valid();
        assert new Vocabulary("📱".repeat(50)).valid();
        for (String value : new String[]{"<|", "term<|en|>", "a\tb", "\u0000", "a\u007fb", "\u0085"})
            assert !new Vocabulary(value).valid();
    }
}
