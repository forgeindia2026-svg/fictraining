package com.fic.training.entity;

import com.fic.training.model.Enums.ReadinessStatus;
import com.fic.training.model.Enums.TrainingStage;
import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "candidate_profiles")
public class CandidateProfile {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @OneToOne(optional = false)
    @JoinColumn(name = "user_id", nullable = false, unique = true)
    private User user;

    @ManyToOne(optional = false)
    @JoinColumn(name = "bank_id", nullable = false)
    private Bank bank;

    @Enumerated(EnumType.STRING)
    @Column(name = "current_stage", nullable = false, length = 32)
    private TrainingStage currentStage = TrainingStage.BANK_PREP;

    @Enumerated(EnumType.STRING)
    @Column(name = "readiness_status", nullable = false, length = 32)
    private ReadinessStatus readinessStatus = ReadinessStatus.IN_PROGRESS;

    @Column(name = "bank_prep_completed", nullable = false)
    private boolean bankPrepCompleted = false;

    @Column(name = "completed_module_ids", columnDefinition = "TEXT")
    private String completedModuleIds;

    @Column(name = "watched_module_ids", columnDefinition = "TEXT")
    private String watchedModuleIds;

    @Column(name = "completed_nism_module_ids", columnDefinition = "TEXT")
    private String completedNismModuleIds;

    @Column(name = "checked_grooming_items", columnDefinition = "TEXT")
    private String checkedGroomingItems;

    @Column(name = "self_intro_script", columnDefinition = "TEXT")
    private String selfIntroScript;

    @Column(name = "overall_score", precision = 5, scale = 2)
    private BigDecimal overallScore;

    @Column(name = "interview_ready_at")
    private Instant interviewReadyAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public User getUser() { return user; }
    public void setUser(User user) { this.user = user; }
    public Bank getBank() { return bank; }
    public void setBank(Bank bank) { this.bank = bank; }
    public TrainingStage getCurrentStage() { return currentStage; }
    public void setCurrentStage(TrainingStage currentStage) { this.currentStage = currentStage; }
    public ReadinessStatus getReadinessStatus() { return readinessStatus; }
    public void setReadinessStatus(ReadinessStatus readinessStatus) { this.readinessStatus = readinessStatus; }
    public boolean isBankPrepCompleted() { return bankPrepCompleted; }
    public void setBankPrepCompleted(boolean bankPrepCompleted) { this.bankPrepCompleted = bankPrepCompleted; }
    public String getCompletedModuleIds() { return completedModuleIds; }
    public void setCompletedModuleIds(String completedModuleIds) { this.completedModuleIds = completedModuleIds; }
    public String getWatchedModuleIds() { return watchedModuleIds; }
    public void setWatchedModuleIds(String watchedModuleIds) { this.watchedModuleIds = watchedModuleIds; }
    public String getCompletedNismModuleIds() { return completedNismModuleIds; }
    public void setCompletedNismModuleIds(String completedNismModuleIds) { this.completedNismModuleIds = completedNismModuleIds; }
    public String getCheckedGroomingItems() { return checkedGroomingItems; }
    public void setCheckedGroomingItems(String checkedGroomingItems) { this.checkedGroomingItems = checkedGroomingItems; }
    public String getSelfIntroScript() { return selfIntroScript; }
    public void setSelfIntroScript(String selfIntroScript) { this.selfIntroScript = selfIntroScript; }
    public BigDecimal getOverallScore() { return overallScore; }
    public void setOverallScore(BigDecimal overallScore) { this.overallScore = overallScore; }
    public Instant getInterviewReadyAt() { return interviewReadyAt; }
    public void setInterviewReadyAt(Instant interviewReadyAt) { this.interviewReadyAt = interviewReadyAt; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
