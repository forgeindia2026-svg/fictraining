package com.fic.training.entity;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "banks")
public class Bank {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false, unique = true, length = 120)
    private String name;

    @Column(nullable = false, unique = true, length = 24)
    private String code;

    @Column(name = "role_title", nullable = false, length = 160)
    private String roleTitle;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(name = "logo_s3_key")
    private String logoS3Key;

    @Column(name = "is_active", nullable = false)
    private boolean active = true;

    @Column(name = "assessment_question_count", nullable = false)
    private int assessmentQuestionCount = 0;

    @Column(name = "assessment_timer_minutes", nullable = false)
    private int assessmentTimerMinutes = 0;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getCode() { return code; }
    public void setCode(String code) { this.code = code; }
    public String getRoleTitle() { return roleTitle; }
    public void setRoleTitle(String roleTitle) { this.roleTitle = roleTitle; }
    public String getDescription() { return description; }
    public void setDescription(String description) { this.description = description; }
    public String getLogoS3Key() { return logoS3Key; }
    public void setLogoS3Key(String logoS3Key) { this.logoS3Key = logoS3Key; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
    public int getAssessmentQuestionCount() { return assessmentQuestionCount; }
    public void setAssessmentQuestionCount(int assessmentQuestionCount) { this.assessmentQuestionCount = assessmentQuestionCount; }
    public int getAssessmentTimerMinutes() { return assessmentTimerMinutes; }
    public void setAssessmentTimerMinutes(int assessmentTimerMinutes) { this.assessmentTimerMinutes = assessmentTimerMinutes; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
}
