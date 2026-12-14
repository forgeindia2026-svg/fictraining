package com.fic.training.service;

import java.io.IOException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.text.PDFTextStripper;
import org.springframework.stereotype.Service;

@Service
public class AssessmentPdfParserService {

    public record ParsedMcq(
            int number,
            String question,
            String optionA,
            String optionB,
            String optionC,
            String optionD,
            int correctIndex,
            boolean answerKeyDetected) {}

    public record ParseResult(
            List<ParsedMcq> questions,
            int totalTextCharacters,
            int missingAnswerCount,
            List<String> warnings) {}

    private static final Pattern PAGE_NOISE = Pattern.compile(
            "^(?:page\\s+\\d+(?:\\s+of\\s+\\d+)?|.*\\bpage\\s+\\d+\\s+of\\s+\\d+|\\d+\\s*/\\s*\\d+|[-_]{3,})$",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern ANSWER_KEY_HEADER = Pattern.compile(
            "^(?:complete\\s+)?(?:answer\\s*key|answers|correct\\s*answers|key)(?:\\s*\\([^)]*\\))?\\s*[:\\-]?\\s*$|^Q#\\s+Correct\\s+Answer\\b.*$",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern ANSWER_KEY_ENTRY = Pattern.compile(
            "(?:^|\\s)(?:Q\\.?\\s*)?0*(\\d{1,4})(?:\\s*[).:\\-]\\s*\\(?([A-Da-d])\\)?|\\s+([A-D])\\s*[).:]|\\s+\\(([A-D])\\))(?=$|[\\s,;])");
    private static final Pattern QUESTION_START = Pattern.compile(
            "^(?:Question\\s+|Q\\.?\\s*)?(\\d{1,4})\\s*[).:\\-]\\s+(.+)$",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern OPTION_LINE = Pattern.compile(
            "^(?:\\(([A-Da-d])\\)|([A-Da-d])\\s*[).:\\-])\\s*(.+)$");
    private static final Pattern INLINE_ANSWER = Pattern.compile(
            "^(?:Correct\\s+Answer|Correct\\s+Option|Answer|Ans\\.?)\\s*[:.\\-]?\\s*(?:Option\\s+)?\\(?([A-Da-d])\\)?(?:[).:\\s].*)?$",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern INLINE_OPTION_SPLIT = Pattern.compile(
            "\\s{2,}(?=(?:\\([A-Da-d]\\)|[A-Da-d][).])\\s+)");

    /**
     * Extracts text from an uploaded PDF and parses numbered multiple-choice questions.
     */
    public ParseResult parsePdf(byte[] pdfBytes) throws IOException {
        if (pdfBytes == null || pdfBytes.length == 0) {
            throw new IllegalArgumentException("Uploaded PDF file is empty.");
        }
        try (PDDocument doc = Loader.loadPDF(pdfBytes)) {
            PDFTextStripper stripper = new PDFTextStripper();
            stripper.setSortByPosition(true);
            String text = stripper.getText(doc);
            return parseText(text);
        }
    }

    /**
     * Parses structured MCQ text (numbered questions, A-D options, inline or trailing Answer Key).
     */
    public ParseResult parseText(String rawText) {
        String normalized = (rawText == null ? "" : rawText)
                .replace("\r\n", "\n")
                .replace('\r', '\n')
                .replace('\u00A0', ' ');

        if (normalized.trim().isEmpty()) {
            return new ParseResult(
                    List.of(),
                    0,
                    0,
                    List.of("No selectable text found in PDF. Ensure it is a text PDF rather than a scanned image."));
        }

        String[] allLines = normalized.split("\n");
        int answerSectionIdx = findAnswerKeyHeaderIndex(allLines);

        Map<Integer, Integer> trailingAnswerKey = new HashMap<>();
        int questionLimitLine = allLines.length;
        if (answerSectionIdx >= 0) {
            questionLimitLine = answerSectionIdx;
            for (int i = answerSectionIdx + 1; i < allLines.length; i++) {
                String line = allLines[i].trim();
                if (line.isEmpty() || PAGE_NOISE.matcher(line).matches()) continue;
                if (ANSWER_KEY_HEADER.matcher(line).matches()) continue;
                Matcher m = ANSWER_KEY_ENTRY.matcher(line);
                while (m.find()) {
                    int qNo = Integer.parseInt(m.group(1));
                    String letter = m.group(2) != null
                            ? m.group(2)
                            : (m.group(3) != null ? m.group(3) : m.group(4));
                    if (qNo > 0 && letter != null) {
                        trailingAnswerKey.putIfAbsent(qNo, letterToIndex(letter));
                    }
                }
            }
        }

        List<String> expandedLines = new ArrayList<>();
        for (int i = 0; i < questionLimitLine; i++) {
            String trimmed = allLines[i].trim();
            if (trimmed.isEmpty() || PAGE_NOISE.matcher(trimmed).matches()) continue;
            String[] parts = INLINE_OPTION_SPLIT.split(trimmed);
            for (String part : parts) {
                String p = part.trim();
                if (!p.isEmpty()) expandedLines.add(p);
            }
        }

        List<MutableDraft> drafts = new ArrayList<>();
        MutableDraft current = null;

        for (String line : expandedLines) {
            Matcher ansMatcher = INLINE_ANSWER.matcher(line);
            if (ansMatcher.matches() && current != null) {
                current.correctIndex = letterToIndex(ansMatcher.group(1));
                current.hasInlineAnswer = true;
                current.lastOptionIndex = -1;
                continue;
            }

            Matcher optMatcher = OPTION_LINE.matcher(line);
            if (optMatcher.matches() && current != null) {
                String letter = optMatcher.group(1) != null ? optMatcher.group(1) : optMatcher.group(2);
                int idx = letterToIndex(letter);
                String optText = optMatcher.group(3).trim();
                // Strip inline answer accidentally left on last option e.g. "(d) None   Ans: B"
                int ansInlinePos = optText.toLowerCase().indexOf("ans:");
                if (ansInlinePos > 0) {
                    String tail = optText.substring(ansInlinePos);
                    Matcher tailMatcher = INLINE_ANSWER.matcher(tail);
                    if (tailMatcher.matches()) {
                        current.correctIndex = letterToIndex(tailMatcher.group(1));
                        current.hasInlineAnswer = true;
                        optText = optText.substring(0, ansInlinePos).trim();
                    }
                }
                current.setOption(idx, optText);
                current.lastOptionIndex = idx;
                continue;
            }

            Matcher qMatcher = QUESTION_START.matcher(line);
            if (qMatcher.matches()) {
                if (current != null) drafts.add(current);
                current = new MutableDraft();
                current.number = Integer.parseInt(qMatcher.group(1));
                current.question.append(qMatcher.group(2).trim());
                continue;
            }

            if (current != null) {
                if (current.lastOptionIndex >= 0) {
                    current.appendOption(current.lastOptionIndex, line);
                } else {
                    current.question.append(' ').append(line);
                }
            }
        }
        if (current != null) drafts.add(current);

        List<ParsedMcq> parsed = new ArrayList<>();
        int missingAnswers = 0;
        int skippedIncomplete = 0;

        for (MutableDraft d : drafts) {
            String qText = d.question.toString().replaceAll("\\s+", " ").trim();
            String optA = clean(d.options[0]);
            String optB = clean(d.options[1]);
            String optC = clean(d.options[2]);
            String optD = clean(d.options[3]);
            if (qText.isEmpty() || optA.isEmpty() || optB.isEmpty()) {
                skippedIncomplete++;
                continue;
            }

            boolean detected = d.hasInlineAnswer;
            int corrIdx = d.correctIndex;
            if (!detected && trailingAnswerKey.containsKey(d.number)) {
                corrIdx = trailingAnswerKey.get(d.number);
                detected = true;
            }

            int validOptionCount = 2 + (optC.isEmpty() ? 0 : 1) + (optD.isEmpty() ? 0 : 1);
            if (corrIdx < 0 || corrIdx >= validOptionCount) {
                corrIdx = 0;
                detected = false;
            }
            if (!detected) missingAnswers++;

            parsed.add(new ParsedMcq(
                    d.number,
                    qText,
                    optA,
                    optB,
                    optC.isEmpty() ? null : optC,
                    optD.isEmpty() ? null : optD,
                    corrIdx,
                    detected));
        }

        List<String> warnings = new ArrayList<>();
        if (parsed.isEmpty()) {
            warnings.add("Could not detect numbered MCQ blocks (expected e.g. '1. Question' with 'A) ... B) ...').");
        } else {
            if (missingAnswers > 0) {
                warnings.add(missingAnswers + " question(s) did not have a detectable Answer/Key and defaulted to Option A — please review before publishing.");
            }
            if (skippedIncomplete > 0) {
                warnings.add(skippedIncomplete + " malformed block(s) with fewer than 2 options were skipped.");
            }
        }

        return new ParseResult(parsed, normalized.length(), missingAnswers, warnings);
    }

    private static int findAnswerKeyHeaderIndex(String[] lines) {
        // Scan top-down past intro title lines so multi-page Answer Keys split from the first key header
        int start = Math.min(lines.length, 3);
        for (int i = start; i < lines.length; i++) {
            if (ANSWER_KEY_HEADER.matcher(lines[i].trim()).matches()) {
                return i;
            }
        }
        return -1;
    }

    private static int letterToIndex(String letter) {
        if (letter == null || letter.isEmpty()) return 0;
        return switch (Character.toUpperCase(letter.charAt(0))) {
            case 'B' -> 1;
            case 'C' -> 2;
            case 'D' -> 3;
            default -> 0;
        };
    }

    private static String clean(String raw) {
        return raw == null ? "" : raw.replaceAll("\\s+", " ").trim();
    }

    private static class MutableDraft {
        int number;
        final StringBuilder question = new StringBuilder();
        final String[] options = new String[] { "", "", "", "" };
        int correctIndex = 0;
        boolean hasInlineAnswer = false;
        int lastOptionIndex = -1;

        void setOption(int idx, String val) {
            if (idx >= 0 && idx < 4) options[idx] = val;
        }

        void appendOption(int idx, String val) {
            if (idx >= 0 && idx < 4) {
                options[idx] = (options[idx] + " " + val).trim();
            }
        }
    }
}
