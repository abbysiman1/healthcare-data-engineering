-- Healthcare Data Engineering Project
-- SQL analysis queries
-- Database: data/processed/healthcare.db
--
-- IMPORTANT:
-- The source patient table contains direct identifiers (names, SSNs,
-- driver's license/passport numbers, and addresses). Do not publish raw
-- patient-level records or screenshots containing identifying information.
-- This dataset is synthetic; interpret trends as findings within this dataset,
-- not as evidence of real-world healthcare trends.

-- ============================================================
-- 1. OVERALL DATASET SUMMARY
-- ============================================================

-- Total encounters, unique patients, and average encounters per patient
SELECT
    COUNT(*) AS total_encounters,
    COUNT(DISTINCT PATIENT) AS unique_patients,
    ROUND(
        1.0 * COUNT(*) / COUNT(DISTINCT PATIENT),
        2
    ) AS avg_encounters_per_patient
FROM encounters;


-- ============================================================
-- 2. ENCOUNTER DATE ANALYSIS
-- ============================================================

-- Earliest and latest encounter dates
SELECT
    MIN(START) AS earliest_encounter,
    MAX(START) AS latest_encounter
FROM encounters
WHERE START IS NOT NULL;


-- Monthly encounter volume
SELECT
    strftime('%Y-%m', START) AS encounter_month,
    COUNT(*) AS total_encounters
FROM encounters
WHERE START IS NOT NULL
GROUP BY encounter_month
ORDER BY encounter_month;


-- Annual encounter volume and unique patients
SELECT
    strftime('%Y', START) AS encounter_year,
    COUNT(*) AS total_encounters,
    COUNT(DISTINCT PATIENT) AS unique_patients
FROM encounters
WHERE START IS NOT NULL
GROUP BY encounter_year
ORDER BY encounter_year;


-- ============================================================
-- 3. PATIENT AGE ANALYSIS
-- ============================================================

-- Patient age at the time of each encounter.
-- The source dates are stored as timestamp strings, so substr(..., 1, 10)
-- extracts the YYYY-MM-DD portion before comparing calendar dates.
WITH encounter_ages AS (
    SELECT
        e.Id AS encounter_id,
        e.PATIENT,
        CAST(substr(e.START, 1, 4) AS INTEGER)
          - CAST(substr(p.BIRTHDATE, 1, 4) AS INTEGER)
          - CASE
                WHEN substr(e.START, 6, 5) < substr(p.BIRTHDATE, 6, 5)
                THEN 1
                ELSE 0
            END AS age_at_encounter
    FROM encounters e
    JOIN patients p
        ON e.PATIENT = p.Id
    WHERE e.START IS NOT NULL
      AND p.BIRTHDATE IS NOT NULL
)
SELECT
    MIN(age_at_encounter) AS min_age,
    MAX(age_at_encounter) AS max_age,
    ROUND(AVG(age_at_encounter), 1) AS avg_age
FROM encounter_ages;


-- Check for encounters before a patient's birthdate or missing birthdates
SELECT
    COUNT(*) AS total_encounters,
    SUM(
        CASE
            WHEN DATE(e.START) < DATE(p.BIRTHDATE) THEN 1
            ELSE 0
        END
    ) AS encounters_before_birth,
    SUM(
        CASE
            WHEN p.BIRTHDATE IS NULL THEN 1
            ELSE 0
        END
    ) AS encounters_without_birthdate
FROM encounters e
JOIN patients p
    ON e.PATIENT = p.Id;


-- ============================================================
-- 4. ENCOUNTER TYPE / UTILIZATION ANALYSIS
-- ============================================================

-- Encounter counts and percentages by encounter class
SELECT
    ENCOUNTERCLASS,
    COUNT(*) AS total_encounters,
    ROUND(
        100.0 * COUNT(*) / (SELECT COUNT(*) FROM encounters),
        1
    ) AS percentage_of_encounters
FROM encounters
GROUP BY ENCOUNTERCLASS
ORDER BY total_encounters DESC;


-- ============================================================
-- 5. HEALTHCARE COST ANALYSIS
-- ============================================================

-- Average base cost, total claim cost, and payer coverage by encounter class
SELECT
    ENCOUNTERCLASS,
    COUNT(*) AS encounters,
    ROUND(AVG(BASE_ENCOUNTER_COST), 2) AS avg_base_cost,
    ROUND(AVG(TOTAL_CLAIM_COST), 2) AS avg_claim_cost,
    ROUND(AVG(PAYER_COVERAGE), 2) AS avg_payer_coverage
FROM encounters
GROUP BY ENCOUNTERCLASS
ORDER BY avg_claim_cost DESC;


-- Overall claim costs, payer coverage, amount not covered, and coverage rate
SELECT
    ROUND(SUM(TOTAL_CLAIM_COST), 2) AS total_claim_cost,
    ROUND(SUM(PAYER_COVERAGE), 2) AS total_payer_coverage,
    ROUND(
        SUM(TOTAL_CLAIM_COST - PAYER_COVERAGE),
        2
    ) AS amount_not_covered_by_payers,
    ROUND(
        100.0 * SUM(PAYER_COVERAGE) / SUM(TOTAL_CLAIM_COST),
        1
    ) AS overall_payer_coverage_percentage
FROM encounters
WHERE TOTAL_CLAIM_COST > 0;


-- Average encounter-level payer coverage percentage by encounter class.
-- This is an unweighted average of encounter-level percentages, not a
-- dollar-weighted coverage rate.
SELECT
    ENCOUNTERCLASS,
    COUNT(*) AS encounters,
    ROUND(
        AVG(
            100.0 * PAYER_COVERAGE
            / NULLIF(TOTAL_CLAIM_COST, 0)
        ),
        1
    ) AS avg_coverage_percentage
FROM encounters
WHERE TOTAL_CLAIM_COST > 0
GROUP BY ENCOUNTERCLASS
ORDER BY avg_coverage_percentage DESC;


-- ============================================================
-- 6. PATIENT-LEVEL SPENDING ANALYSIS
-- ============================================================

-- Top 10 patients by cumulative claim cost.
-- Patient IDs are included for analysis only; do not publish them.
SELECT
    PATIENT,
    COUNT(*) AS encounters,
    ROUND(SUM(TOTAL_CLAIM_COST), 2) AS total_claim_cost,
    ROUND(AVG(TOTAL_CLAIM_COST), 2) AS avg_claim_cost
FROM encounters
GROUP BY PATIENT
ORDER BY total_claim_cost DESC
LIMIT 10;


-- Percentage of total claim costs attributable to the top 10 patients
WITH patient_costs AS (
    SELECT
        PATIENT,
        SUM(TOTAL_CLAIM_COST) AS total_cost
    FROM encounters
    GROUP BY PATIENT
),
ranked AS (
    SELECT
        PATIENT,
        total_cost,
        ROW_NUMBER() OVER (ORDER BY total_cost DESC) AS spending_rank
    FROM patient_costs
)
SELECT
    ROUND(
        SUM(
            CASE
                WHEN spending_rank <= 10 THEN total_cost
                ELSE 0
            END
        ),
        2
    ) AS top_10_patient_claim_cost,
    ROUND(SUM(total_cost), 2) AS all_patient_claim_cost,
    ROUND(
        100.0 * SUM(
            CASE
                WHEN spending_rank <= 10 THEN total_cost
                ELSE 0
            END
        ) / SUM(total_cost),
        1
    ) AS top_10_share_of_total_claim_cost,
    COUNT(*) AS total_patients
FROM ranked;


-- Encounter-type breakdown for the patient with the highest cumulative
-- claim costs. Uses a subquery so the patient ID does not need to be hardcoded.
WITH patient_totals AS (
    SELECT
        PATIENT,
        SUM(TOTAL_CLAIM_COST) AS total_claim_cost
    FROM encounters
    GROUP BY PATIENT
),
highest_cost_patient AS (
    SELECT PATIENT
    FROM patient_totals
    ORDER BY total_claim_cost DESC
    LIMIT 1
)
SELECT
    ENCOUNTERCLASS,
    COUNT(*) AS encounters,
    ROUND(SUM(TOTAL_CLAIM_COST), 2) AS total_claim_cost,
    ROUND(AVG(TOTAL_CLAIM_COST), 2) AS avg_claim_cost
FROM encounters
WHERE PATIENT = (SELECT PATIENT FROM highest_cost_patient)
GROUP BY ENCOUNTERCLASS
ORDER BY total_claim_cost DESC;
