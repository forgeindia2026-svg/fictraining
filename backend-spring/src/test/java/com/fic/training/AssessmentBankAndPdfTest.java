package com.fic.training;

import static org.assertj.core.api.Assertions.assertThat;

import com.fic.training.entity.Bank;
import com.fic.training.repository.BankRepository;
import com.fic.training.service.AssessmentBankService;
import com.fic.training.service.AssessmentPdfParserService;
import java.io.ByteArrayOutputStream;
import java.util.List;
import java.util.Map;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.apache.pdfbox.pdmodel.PDPageContentStream;
import org.apache.pdfbox.pdmodel.font.PDType1Font;
import org.apache.pdfbox.pdmodel.font.Standard14Fonts;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;

@SpringBootTest
@ActiveProfiles("test")
class AssessmentBankAndPdfTest {

    @Autowired
    private AssessmentPdfParserService pdfParserService;

    @Autowired
    private AssessmentBankService assessmentBankService;

    @Autowired
    private BankRepository bankRepo;

    @Test
    void parsesInlineAndAnswerKeyMcqFormatsFromTextAndRealPdf() throws Exception {
        String sampleText = """
                1. What does KYC stand for in Indian banking?
                A) Know Your Credit
                B) Know Your Customer
                C) Keep Your Cash
                D) Key Yield Calculation
                Answer: B

                2. Which institution regulates commercial banks in India?
                (a) SEBI
                (b) IRDAI
                (c) Reserve Bank of India
                (d) NABARD

                3. What is CASA ratio?
                A) Current and Savings Account ratio
                B) Credit and Assets ratio
                C) Cash at ATM
                D) None of these

                Answer Key
                2. C   3. A
                """;

        AssessmentPdfParserService.ParseResult textRes = pdfParserService.parseText(sampleText);
        assertThat(textRes.questions()).hasSize(3);
        assertThat(textRes.missingAnswerCount()).isZero();
        assertThat(textRes.questions().get(0).correctIndex()).isEqualTo(1);
        assertThat(textRes.questions().get(1).correctIndex()).isEqualTo(2);
        assertThat(textRes.questions().get(2).correctIndex()).isEqualTo(0);

        // Generate a real PDF using PDFBox and verify binary PDF parsing end-to-end
        byte[] pdfBytes;
        try (PDDocument doc = new PDDocument();
             ByteArrayOutputStream baos = new ByteArrayOutputStream()) {
            PDPage page = new PDPage();
            doc.addPage(page);
            try (PDPageContentStream cs = new PDPageContentStream(doc, page)) {
                cs.beginText();
                cs.setFont(new PDType1Font(Standard14Fonts.FontName.HELVETICA), 11);
                cs.setLeading(14.5f);
                cs.newLineAtOffset(50, 740);
                for (String line : List.of(
                        "1. Primary objective of AML guidelines?",
                        "A) Increase loan charges",
                        "B) Prevent money laundering",
                        "C) Close savings accounts",
                        "D) Skip verification",
                        "Answer: B")) {
                    cs.showText(line);
                    cs.newLine();
                }
                cs.endText();
            }
            doc.save(baos);
            pdfBytes = baos.toByteArray();
        }

        AssessmentPdfParserService.ParseResult pdfRes = pdfParserService.parsePdf(pdfBytes);
        assertThat(pdfRes.questions()).hasSize(1);
        assertThat(pdfRes.questions().get(0).question()).contains("AML guidelines");
        assertThat(pdfRes.questions().get(0).correctIndex()).isEqualTo(1);
    }

    @Test
    void parsesTwoColumnCompleteAnswerKeyTableAndStripsPageFooters() {
        String sampleText = """
                HDFC Bank Practice Test

                1. Where was HDFC Bank's first corporate office opened?
                A) Nariman Point   B) Sandoz House, Worli, Mumbai   C) Connaught Place   D) MG Road

                2. Why did RBI classify HDFC Bank as D-SIB?
                A) Foreign branches   B) Size and interconnectedness   C) Rural only   D) Digital only

                3. How does healthy CASA support HDFC Bank?
                A) Lowers cost of funds   B) Increases expenses   C) Zero period   D) Stops ATM

                4. Which HDFC platform is built for merchants?
                A) PayZapp   B) SmartHub Vyapar   C) MyCards   D) DigiLocker
                HDFC Bank & Basic Banking 50-MCQ Practice Test Page 1 of 10

                Complete Answer Key (Questions 1-50)
                Q# Correct Answer                          Q# Correct Answer
                01 B) Sandoz House, Worli, Mumbai          03 A) Lowers cost of funds
                02 B) Size and interconnectedness          04 B) SmartHub Vyapar
                HDFC Bank & Basic Banking 50-MCQ Practice Test Page 10 of 10
                """;

        AssessmentPdfParserService.ParseResult res = pdfParserService.parseText(sampleText);
        assertThat(res.questions()).hasSize(4);
        assertThat(res.missingAnswerCount()).isZero();
        assertThat(res.questions().get(0).correctIndex()).isEqualTo(1); // B
        assertThat(res.questions().get(1).correctIndex()).isEqualTo(1); // B
        assertThat(res.questions().get(2).correctIndex()).isEqualTo(0); // A
        assertThat(res.questions().get(3).correctIndex()).isEqualTo(1); // B
        assertThat(res.questions().get(3).optionD()).isEqualTo("DigiLocker");
    }

    @Test
    void bankAssessmentConfigCapsQuestionCountAndPersistsTimer() {
        Bank hdfc = bankRepo.findByCodeIgnoreCase("HDFC").orElseThrow();
        List<AssessmentBankService.QuestionPayload> batch = java.util.stream.IntStream.rangeClosed(1, 10)
                .mapToObj(i -> new AssessmentBankService.QuestionPayload(
                        "Banking Question " + i,
                        "Opt A" + i,
                        "Opt B" + i,
                        "Opt C" + i,
                        "Opt D" + i,
                        i % 4))
                .toList();

        assessmentBankService.saveBulk(hdfc.getId(), true, batch);
        Bank updated = assessmentBankService.updateAssessmentConfig(hdfc.getId(), 5, 45);

        Map<String, Object> paper = assessmentBankService.buildCandidateAssessmentPaper(updated, 70.0);
        assertThat(paper.get("totalBankQuestions")).isEqualTo(10);
        assertThat(paper.get("questionCount")).isEqualTo(5);
        assertThat(paper.get("timerMinutes")).isEqualTo(45);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> questions = (List<Map<String, Object>>) paper.get("questions");
        assertThat(questions).hasSize(5);
    }
}
