package com.fic.training.repository;

import com.fic.training.entity.MockInterview;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MockInterviewRepository extends JpaRepository<MockInterview, UUID> {
    List<MockInterview> findByCandidateIdOrderByCompletedAtDesc(UUID candidateId);
    List<MockInterview> findAllByOrderByCompletedAtDesc();
}
