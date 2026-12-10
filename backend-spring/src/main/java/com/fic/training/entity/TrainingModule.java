package com.fic.training.entity;

import jakarta.persistence.*;
import java.util.UUID;

@Entity
@Table(name = "training_modules")
public class TrainingModule {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(optional = false)
    @JoinColumn(name = "bank_id", nullable = false)
    private Bank bank;

    @Column(nullable = false, length = 32)
    private String category = "BANK_PREP";

    @Column(name = "day_number", nullable = false)
    private int dayNumber = 1;

    @Column(name = "day_title", length = 120)
    private String dayTitle;

    @Column(nullable = false, length = 200)
    private String title;

    @Column(name = "content_type", nullable = false, length = 32)
    private String contentType = "VIDEO";

    @Column(name = "s3_key")
    private String s3Key;

    @Column(name = "pdf_s3_key", length = 500)
    private String pdfS3Key;

    @Column(name = "thumbnail_s3_key", length = 500)
    private String thumbnailS3Key;

    @Column(name = "sequence_order", nullable = false)
    private int sequenceOrder = 1;

    @Column(name = "demo_question", columnDefinition = "TEXT")
    private String demoQuestion;

    @Column(name = "demo_option_a", columnDefinition = "TEXT")
    private String demoOptionA;

    @Column(name = "demo_option_b", columnDefinition = "TEXT")
    private String demoOptionB;

    @Column(name = "demo_option_c", columnDefinition = "TEXT")
    private String demoOptionC;

    @Column(name = "demo_option_d", columnDefinition = "TEXT")
    private String demoOptionD;

    @Column(name = "demo_correct_index")
    private Integer demoCorrectIndex;

    @Column(name = "demo_questions_json", columnDefinition = "TEXT")
    private String demoQuestionsJson;

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public Bank getBank() { return bank; }
    public void setBank(Bank bank) { this.bank = bank; }
    public String getCategory() { return category; }
    public void setCategory(String category) { this.category = category; }
    public int getDayNumber() { return dayNumber; }
    public void setDayNumber(int dayNumber) { this.dayNumber = dayNumber; }
    public String getDayTitle() { return dayTitle; }
    public void setDayTitle(String dayTitle) { this.dayTitle = dayTitle; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getContentType() { return contentType; }
    public void setContentType(String contentType) { this.contentType = contentType; }
    public String getS3Key() { return s3Key; }
    public void setS3Key(String s3Key) { this.s3Key = s3Key; }
    public String getPdfS3Key() { return pdfS3Key; }
    public void setPdfS3Key(String pdfS3Key) { this.pdfS3Key = pdfS3Key; }
    public String getThumbnailS3Key() { return thumbnailS3Key; }
    public void setThumbnailS3Key(String thumbnailS3Key) { this.thumbnailS3Key = thumbnailS3Key; }
    public int getSequenceOrder() { return sequenceOrder; }
    public void setSequenceOrder(int sequenceOrder) { this.sequenceOrder = sequenceOrder; }
    public String getDemoQuestion() { return demoQuestion; }
    public void setDemoQuestion(String demoQuestion) { this.demoQuestion = demoQuestion; }
    public String getDemoOptionA() { return demoOptionA; }
    public void setDemoOptionA(String demoOptionA) { this.demoOptionA = demoOptionA; }
    public String getDemoOptionB() { return demoOptionB; }
    public void setDemoOptionB(String demoOptionB) { this.demoOptionB = demoOptionB; }
    public String getDemoOptionC() { return demoOptionC; }
    public void setDemoOptionC(String demoOptionC) { this.demoOptionC = demoOptionC; }
    public String getDemoOptionD() { return demoOptionD; }
    public void setDemoOptionD(String demoOptionD) { this.demoOptionD = demoOptionD; }
    public Integer getDemoCorrectIndex() { return demoCorrectIndex; }
    public void setDemoCorrectIndex(Integer demoCorrectIndex) { this.demoCorrectIndex = demoCorrectIndex; }
    public String getDemoQuestionsJson() { return demoQuestionsJson; }
    public void setDemoQuestionsJson(String demoQuestionsJson) { this.demoQuestionsJson = demoQuestionsJson; }
}
