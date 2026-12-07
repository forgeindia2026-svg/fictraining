package com.fic.training.repository;

import com.fic.training.entity.AssessmentAttempt;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AssessmentAttemptRepository extends JpaRepository<AssessmentAttempt, UUID> {
    List<AssessmentAttempt> findByCandidateIdOrderByAttemptNumberAsc(UUID candidateId);
}
