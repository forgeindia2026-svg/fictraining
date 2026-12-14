package com.fic.training.service;

import com.fic.training.entity.AssessmentQuestion;
import com.fic.training.entity.Bank;
import com.fic.training.repository.AssessmentQuestionRepository;
import com.fic.training.repository.BankRepository;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AssessmentBankService {

    public record QuestionPayload(
            String question,
            String optionA,
            String optionB,
            String optionC,
            String optionD,
            Integer correctIndex) {}

    private final BankRepository bankRepo;
    private final AssessmentQuestionRepository questionRepo;

    public AssessmentBankService(
            BankRepository bankRepo,
            AssessmentQuestionRepository questionRepo) {
        this.bankRepo = bankRepo;
        this.questionRepo = questionRepo;
    }

    public Bank requireBank(UUID bankId) {
        return bankRepo.findById(bankId)
                .orElseThrow(() -> new IllegalArgumentException("Bank not found: " + bankId));
    }

    public List<AssessmentQuestion> listForBank(UUID bankId) {
        return questionRepo.findByBankIdOrderBySequenceOrderAscCreatedAtAsc(bankId);
    }

    @Transactional
    public Bank updateAssessmentConfig(UUID bankId, int questionCount, int timerMinutes) {
        Bank bank = requireBank(bankId);
        bank.setAssessmentQuestionCount(Math.max(0, questionCount));
        bank.setAssessmentTimerMinutes(Math.max(0, timerMinutes));
        return bankRepo.save(bank);
    }

    @Transactional
    public List<AssessmentQuestion> saveBulk(
            UUID bankId,
            boolean replaceExisting,
            List<QuestionPayload> items) {
        Bank bank = requireBank(bankId);
        if (replaceExisting) {
            questionRepo.deleteByBankId(bankId);
            questionRepo.flush();
        }
        int baseOrder = replaceExisting ? 0 : listForBank(bankId).size();
        List<AssessmentQuestion> toSave = new ArrayList<>();
        int seq = baseOrder;
        if (items != null) {
            for (QuestionPayload item : items) {
                AssessmentQuestion q = buildEntity(bank, item, ++seq);
                if (q != null) toSave.add(q);
            }
        }
        return questionRepo.saveAll(toSave);
    }

    @Transactional
    public AssessmentQuestion createSingle(UUID bankId, QuestionPayload item) {
        Bank bank = requireBank(bankId);
        int nextOrder = listForBank(bankId).size() + 1;
        AssessmentQuestion q = buildEntity(bank, item, nextOrder);
        if (q == null) {
            throw new IllegalArgumentException("Question text and at least Option A & Option B are required.");
        }
        return questionRepo.save(q);
    }

    @Transactional
    public AssessmentQuestion updateSingle(UUID id, QuestionPayload item) {
        AssessmentQuestion q = questionRepo.findById(id)
                .orElseThrow(() -> new IllegalArgumentException("Assessment question not found"));
        String qText = trimToNull(item.question());
        String optA = trimToNull(item.optionA());
        String optB = trimToNull(item.optionB());
        if (qText != null) q.setQuestionText(qText);
        if (optA != null) q.setOptionA(optA);
        if (optB != null) q.setOptionB(optB);
        if (item.optionC() != null) q.setOptionC(trimToNull(item.optionC()));
        if (item.optionD() != null) q.setOptionD(trimToNull(item.optionD()));
        if (item.correctIndex() != null) {
            q.setCorrectIndex(clampCorrectIndex(item.correctIndex(), q.getOptionC(), q.getOptionD()));
        }
        return questionRepo.save(q);
    }

    @Transactional
    public void deleteSingle(UUID id) {
        questionRepo.deleteById(id);
    }

    @Transactional
    public void clearBank(UUID bankId) {
        questionRepo.deleteByBankId(bankId);
    }

    /**
     * Builds the candidate's assessment paper respecting the Bank's configured question count and timer.
     */
    public Map<String, Object> buildCandidateAssessmentPaper(Bank bank, double passThreshold) {
        List<AssessmentQuestion> all = listForBank(bank.getId());
        int configuredCount = bank.getAssessmentQuestionCount();
        List<AssessmentQuestion> selected;
        if (configuredCount > 0 && configuredCount < all.size()) {
            List<AssessmentQuestion> pool = new ArrayList<>(all);
            Collections.shuffle(pool);
            selected = pool.subList(0, configuredCount);
        } else {
            selected = all;
        }

        List<Map<String, Object>> serialized = new ArrayList<>();
        for (AssessmentQuestion q : selected) {
            List<String> options = new ArrayList<>();
            options.add(q.getOptionA());
            options.add(q.getOptionB());
            if (trimToNull(q.getOptionC()) != null) options.add(q.getOptionC().trim());
            if (trimToNull(q.getOptionD()) != null) options.add(q.getOptionD().trim());
            int safeCorrect = Math.max(0, Math.min(options.size() - 1, q.getCorrectIndex()));

            Map<String, Object> entry = new LinkedHashMap<>();
            entry.put("id", q.getId().toString());
            entry.put("question", q.getQuestionText());
            entry.put("options", options);
            entry.put("correctIndex", safeCorrect);
            serialized.add(entry);
        }

        Map<String, Object> res = new LinkedHashMap<>();
        res.put("totalBankQuestions", all.size());
        res.put("questionCount", selected.size());
        res.put("configuredQuestionCount", configuredCount);
        res.put("timerMinutes", bank.getAssessmentTimerMinutes());
        res.put("passThreshold", passThreshold);
        res.put("questions", serialized);
        return res;
    }

    private static AssessmentQuestion buildEntity(Bank bank, QuestionPayload item, int sequenceOrder) {
        if (item == null) return null;
        String qText = trimToNull(item.question());
        String optA = trimToNull(item.optionA());
        String optB = trimToNull(item.optionB());
        if (qText == null || optA == null || optB == null) return null;
        String optC = trimToNull(item.optionC());
        String optD = trimToNull(item.optionD());

        AssessmentQuestion q = new AssessmentQuestion();
        q.setBank(bank);
        q.setQuestionText(qText);
        q.setOptionA(optA);
        q.setOptionB(optB);
        q.setOptionC(optC);
        q.setOptionD(optD);
        q.setCorrectIndex(clampCorrectIndex(item.correctIndex() == null ? 0 : item.correctIndex(), optC, optD));
        q.setSequenceOrder(sequenceOrder);
        return q;
    }

    private static int clampCorrectIndex(int raw, String optC, String optD) {
        int maxIdx = 1 + (trimToNull(optC) != null ? 1 : 0) + (trimToNull(optD) != null ? 1 : 0);
        return Math.max(0, Math.min(maxIdx, raw));
    }

    private static String trimToNull(String val) {
        if (val == null) return null;
        String t = val.trim();
        return t.isEmpty() ? null : t;
    }
}
