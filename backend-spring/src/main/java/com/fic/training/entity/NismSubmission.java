package com.fic.training.entity;

import com.fic.training.model.Enums.ReviewStatus;
import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "nism_submissions")
public class NismSubmission {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(optional = false)
    @JoinColumn(name = "candidate_id", nullable = false)
    private CandidateProfile candidate;

    @Column(name = "screenshot_s3_key", nullable = false)
    private String screenshotS3Key;

    @Column(name = "certificate_no", length = 100)
    private String certificateNo;

    @Column(name = "claimed_score", precision = 5, scale = 2)
    private BigDecimal claimedScore;

    @Column(name = "verified_score", precision = 5, scale = 2)
    private BigDecimal verifiedScore;

    @Enumerated(EnumType.STRING)
    @Column(name = "verification_status", nullable = false, length = 32)
    private ReviewStatus verificationStatus = ReviewStatus.PENDING;

    @Column(name = "reviewer_remarks", columnDefinition = "TEXT")
    private String reviewerRemarks;

    @Column(name = "submitted_at", nullable = false)
    private Instant submittedAt = Instant.now();

    @Column(name = "verified_at")
    private Instant verifiedAt;

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public CandidateProfile getCandidate() { return candidate; }
    public void setCandidate(CandidateProfile candidate) { this.candidate = candidate; }
    public String getScreenshotS3Key() { return screenshotS3Key; }
    public void setScreenshotS3Key(String screenshotS3Key) { this.screenshotS3Key = screenshotS3Key; }
    public String getCertificateNo() { return certificateNo; }
    public void setCertificateNo(String certificateNo) { this.certificateNo = certificateNo; }
    public BigDecimal getClaimedScore() { return claimedScore; }
    public void setClaimedScore(BigDecimal claimedScore) { this.claimedScore = claimedScore; }
    public BigDecimal getVerifiedScore() { return verifiedScore; }
    public void setVerifiedScore(BigDecimal verifiedScore) { this.verifiedScore = verifiedScore; }
    public ReviewStatus getVerificationStatus() { return verificationStatus; }
    public void setVerificationStatus(ReviewStatus verificationStatus) { this.verificationStatus = verificationStatus; }
    public String getReviewerRemarks() { return reviewerRemarks; }
    public void setReviewerRemarks(String reviewerRemarks) { this.reviewerRemarks = reviewerRemarks; }
    public Instant getSubmittedAt() { return submittedAt; }
    public void setSubmittedAt(Instant submittedAt) { this.submittedAt = submittedAt; }
    public Instant getVerifiedAt() { return verifiedAt; }
    public void setVerifiedAt(Instant verifiedAt) { this.verifiedAt = verifiedAt; }
}
