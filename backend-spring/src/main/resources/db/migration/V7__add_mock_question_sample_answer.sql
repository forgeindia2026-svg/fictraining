-- Add sample_answer column to mock_interview_questions and seed/update HDFC Life Q1-Q10 preparation answers
ALTER TABLE mock_interview_questions
    ADD COLUMN IF NOT EXISTS sample_answer TEXT;

DO $$
DECLARE
    v_bank_id UUID;
    v_existing_id UUID;
    v_item RECORD;
BEGIN
    SELECT id INTO v_bank_id
    FROM banks
    WHERE UPPER(code) = 'HDFC' OR LOWER(name) LIKE '%hdfc%'
    ORDER BY created_at ASC
    LIMIT 1;

    IF v_bank_id IS NOT NULL THEN
        FOR v_item IN
            SELECT * FROM (VALUES
                (1, 'a1000000-0000-0000-0000-000000000001'::uuid, 'Self Introduction',
                 'Tell me about yourself.',
                 'Good morning, sir/madam. My name is [Your Name]. I am from [Your Place]. I have completed my [Degree] at [College Name]. I am a hardworking, quick learner, and self-motivated person. I am interested in building my career in the banking and insurance sector. Thank you.'),
                (2, 'a1000000-0000-0000-0000-000000000002'::uuid, 'HR & Behavioral',
                 'Are you a fresher or experienced?',
                 'I am a fresher. I don''t have work experience yet, but I am eager to learn new skills. I am confident that I can adapt quickly and perform well in this role.'),
                (3, 'a1000000-0000-0000-0000-000000000003'::uuid, 'Banking Domain',
                 'What is the job role in HDFC Life?',
                 'The job role in HDFC Life is mainly related to selling life insurance products, explaining policies to customers, generating leads, building customer relationships, and achieving sales targets.'),
                (4, 'a1000000-0000-0000-0000-000000000004'::uuid, 'Banking Domain',
                 'What do you know about HDFC Life Smart Achiever''s Program?',
                 'HDFC Life Smart Achiever''s Program is a career development opportunity that helps candidates build their knowledge and skills in the life insurance industry. It helps improve communication, sales, and customer-handling skills.'),
                (5, 'a1000000-0000-0000-0000-000000000005'::uuid, 'HR & Behavioral',
                 'How are you going to pay the fees?',
                 'My family is supporting me in my career development. I have discussed the program fees with my family, and we are ready to arrange the required amount.'),
                (6, 'a1000000-0000-0000-0000-000000000006'::uuid, 'Sales & Customer Handling',
                 'Why are you interested in sales?',
                 'I am interested in sales because I enjoy interacting with people, understanding their needs, and suggesting suitable solutions. Sales will also help me improve my communication and confidence.'),
                (7, 'a1000000-0000-0000-0000-000000000007'::uuid, 'Sales & Customer Handling',
                 'Are you comfortable talking to customers?',
                 'Yes, I am comfortable talking to customers. I can communicate politely, understand their requirements, and explain products clearly.'),
                (8, 'a1000000-0000-0000-0000-000000000008'::uuid, 'Sales & Customer Handling',
                 'Can you achieve sales targets?',
                 'Yes, I am confident that I can achieve sales targets. I will plan my daily activities, follow up with customers regularly, and work consistently to achieve my goals.'),
                (9, 'a1000000-0000-0000-0000-000000000009'::uuid, 'Banking Domain',
                 'Why do you want to join HDFC Life?',
                 'I want to join HDFC Life because it is a well-known life insurance company. It will give me an opportunity to develop my career, improve my skills, gain industry knowledge, and grow professionally.'),
                (10, 'a1000000-0000-0000-0000-000000000010'::uuid, 'Banking Domain',
                 'What is life insurance?',
                 'Life insurance is a financial protection plan. It provides financial support to the policyholder''s family in case of the policyholder''s death during the policy period, subject to policy terms and conditions.')
            ) AS t(seq, q_id, cat, q_text, a_text)
        LOOP
            SELECT id INTO v_existing_id
            FROM mock_interview_questions
            WHERE bank_id = v_bank_id
              AND LOWER(TRIM(question_text)) = LOWER(TRIM(v_item.q_text))
            LIMIT 1;

            IF v_existing_id IS NOT NULL THEN
                UPDATE mock_interview_questions
                SET sample_answer = v_item.a_text,
                    sequence_order = v_item.seq
                WHERE id = v_existing_id;
            ELSE
                INSERT INTO mock_interview_questions (
                    id, bank_id, category, question_text, sample_answer, sequence_order
                ) VALUES (
                    v_item.q_id, v_bank_id, v_item.cat, v_item.q_text, v_item.a_text, v_item.seq
                )
                ON CONFLICT (id) DO NOTHING;
            END IF;
        END LOOP;
    END IF;
END $$;
