package com.fic.training.repository;

import com.fic.training.entity.NismSubmission;
import com.fic.training.model.Enums.ReviewStatus;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NismSubmissionRepository extends JpaRepository<NismSubmission, UUID> {
    List<NismSubmission> findByCandidateIdOrderBySubmittedAtDesc(UUID candidateId);
    List<NismSubmission> findByVerificationStatusOrderBySubmittedAtAsc(ReviewStatus status);
}
