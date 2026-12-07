package com.fic.training.repository;

import com.fic.training.entity.GroomingSubmission;
import com.fic.training.model.Enums.ReviewStatus;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface GroomingSubmissionRepository extends JpaRepository<GroomingSubmission, UUID> {
    List<GroomingSubmission> findByCandidateIdOrderBySubmittedAtDesc(UUID candidateId);
    List<GroomingSubmission> findByReviewStatusOrderBySubmittedAtAsc(ReviewStatus status);
}
