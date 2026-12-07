package com.fic.training.repository;

import com.fic.training.entity.MockInterviewQuestion;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MockInterviewQuestionRepository extends JpaRepository<MockInterviewQuestion, UUID> {
    List<MockInterviewQuestion> findByBankIdOrderBySequenceOrderAscCreatedAtAsc(UUID bankId);
    List<MockInterviewQuestion> findAllByOrderBySequenceOrderAscCreatedAtAsc();
}
