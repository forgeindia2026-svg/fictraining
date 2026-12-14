package com.fic.training.repository;

import com.fic.training.entity.AssessmentQuestion;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AssessmentQuestionRepository extends JpaRepository<AssessmentQuestion, UUID> {
    List<AssessmentQuestion> findByBankIdOrderBySequenceOrderAscCreatedAtAsc(UUID bankId);
    void deleteByBankId(UUID bankId);
}
