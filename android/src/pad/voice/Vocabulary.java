package pad.voice;

import java.nio.charset.StandardCharsets;
import java.util.LinkedHashSet;
import java.util.Set;

final class Vocabulary {
    static final int LIMIT = 200;
    final String lines;
    final String prompt;
    final int bytes;
    final boolean unsafe;

    Vocabulary(String raw) {
        Set<String> terms = new LinkedHashSet<>();
        boolean invalid = raw.contains("<|");
        for (String line : raw.split("[\\r\\n\\u2028\\u2029]+")) {
            for (int i = 0; i < line.length(); i++) {
                if (Character.isISOControl(line.charAt(i))) invalid = true;
            }
            int start = 0, end = line.length();
            while (start < end && Character.isSpaceChar(line.charAt(start))) start++;
            while (end > start && Character.isSpaceChar(line.charAt(end - 1))) end--;
            if (start < end) terms.add(line.substring(start, end));
        }
        lines = String.join("\n", terms);
        prompt = String.join(", ", terms);
        bytes = prompt.getBytes(StandardCharsets.UTF_8).length;
        unsafe = invalid;
    }

    boolean valid() { return !unsafe && bytes <= LIMIT; }
}
