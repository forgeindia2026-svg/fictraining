package com.fic.training.repository;

import com.fic.training.entity.TrainingModule;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TrainingModuleRepository extends JpaRepository<TrainingModule, UUID> {
    List<TrainingModule> findByBankIdOrderByDayNumberAscSequenceOrderAsc(UUID bankId);
    List<TrainingModule> findByBankIdAndCategoryOrderByDayNumberAscSequenceOrderAsc(UUID bankId, String category);
}
