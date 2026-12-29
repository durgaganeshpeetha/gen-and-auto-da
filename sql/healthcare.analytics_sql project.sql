CREATE TABLE hospitals (
hospital_id SERIAL PRIMARY KEY,
hospital_name VARCHAR(150) UNIQUE NOT NULL
);
SELECT * FROM hospitals;

CREATE TABLE doctors (
    doctor_id SERIAL PRIMARY KEY,
    doctor_name VARCHAR(150) UNIQUE NOT NULL
);

CREATE TABLE admissions (
    admission_id SERIAL PRIMARY KEY,
    patient_name VARCHAR(150) NOT NULL,
    age INT NOT NULL,
    gender VARCHAR(20),
    blood_type VARCHAR(10),
    medical_condition VARCHAR(100) NOT NULL,
    date_of_admission DATE NOT NULL,
    discharge_date DATE NOT NULL,
    doctor_id INT REFERENCES doctors(doctor_id),
    hospital_id INT REFERENCES hospitals(hospital_id),
    insurance_provider VARCHAR(100),
    billing_amount NUMERIC(12, 2),
    room_number VARCHAR(30),
    admission_type VARCHAR(50),
    medication VARCHAR(100),
    test_results VARCHAR(50)
);

CREATE TABLE staging_admissions (
    name TEXT,
    age TEXT,
    gender TEXT,
    blood_type TEXT,
    medical_condition TEXT,
    date_of_admission TEXT,
    doctor TEXT,
    hospital TEXT,
    insurance_provider TEXT,
    billing_amount TEXT,
    room_number TEXT,
    admission_type TEXT,
    discharge_date TEXT,
    medication TEXT,
    test_results TEXT
);
SELECT * FROM staging_admissions;

INSERT INTO hospitals (hospital_name)
SELECT DISTINCT TRIM(hospital)
FROM staging_admissions
WHERE hospital IS NOT NULL AND TRIM(hospital) <> ''
ON CONFLICT (hospital_name) DO NOTHING;

INSERT INTO doctors (doctor_name)
SELECT DISTINCT TRIM(doctor)
FROM staging_admissions
WHERE doctor IS NOT NULL AND TRIM(doctor) <> ''
ON CONFLICT (doctor_name) DO NOTHING;

INSERT INTO admissions (
    patient_name,
    age,
    gender,
    blood_type,
    medical_condition,
    date_of_admission,
    discharge_date,
    doctor_id,
    hospital_id,
    insurance_provider,
    billing_amount,
    room_number,
    admission_type,
    medication,
    test_results
)
SELECT
    TRIM(s.name),
    s.age::INT,
    TRIM(s.gender),
    TRIM(s.blood_type),
    TRIM(s.medical_condition),
    s.date_of_admission::DATE,
    s.discharge_date::DATE,
    d.doctor_id,
    h.hospital_id,
    TRIM(s.insurance_provider),
    ROUND(s.billing_amount::NUMERIC, 2),
    TRIM(s.room_number),
    TRIM(s.admission_type),
    TRIM(s.medication),
    TRIM(s.test_results)
FROM staging_admissions s
LEFT JOIN doctors d
    ON TRIM(s.doctor) = d.doctor_name
LEFT JOIN hospitals h
    ON TRIM(s.hospital) = h.hospital_name;

SELECT
    (SELECT COUNT(*) FROM staging_admissions) AS staging_rows,
    (SELECT COUNT(*) FROM admissions) AS admissions_rows,
    (SELECT COUNT(*) FROM hospitals) AS total_hospitals,
    (SELECT COUNT(*) FROM doctors) AS total_doctors;

WITH monthly_demand AS (
    SELECT
        DATE_TRUNC('month', date_of_admission::DATE)::DATE AS admission_month,
        COUNT(*) AS total_admissions,
        ROUND(AVG(billing_amount::NUMERIC), 2) AS avg_billing
    FROM admissions
    GROUP BY 1
)
SELECT
    admission_month,
    total_admissions,
    avg_billing,
    total_admissions - LAG(total_admissions) OVER (ORDER BY admission_month) AS mom_diff,
    ROUND(
        (
            (total_admissions - LAG(total_admissions) OVER (ORDER BY admission_month))::NUMERIC
            / NULLIF(LAG(total_admissions) OVER (ORDER BY admission_month), 0)
        ) * 100,
        2
    ) AS mom_pct_change
FROM monthly_demand
ORDER BY admission_month;

WITH hospital_counts AS (
    SELECT
        h.hospital_name,
        COUNT(a.admission_id) AS total_admissions,
        ROUND(AVG(a.billing_amount::NUMERIC), 2) AS avg_billing
    FROM admissions a
    JOIN hospitals h ON a.hospital_id = h.hospital_id
    GROUP BY h.hospital_name
),
stats AS (
    SELECT
        AVG(total_admissions) AS overall_avg,
        STDDEV(total_admissions) AS overall_stddev
    FROM hospital_counts
)
SELECT
    hc.hospital_name,
    hc.total_admissions,
    hc.avg_billing,
    ROUND(s.overall_avg, 2) AS avg_admissions_per_hospital,
    ROUND(
        (hc.total_admissions - s.overall_avg) / NULLIF(s.overall_stddev, 0),
        2
    ) AS z_score
FROM hospital_counts hc
CROSS JOIN stats s
ORDER BY hc.total_admissions DESC
LIMIT 15;

SELECT
    medical_condition,
    admission_type,
    COUNT(*) AS total_admissions,
    ROUND(AVG(billing_amount::NUMERIC), 2) AS avg_billing,
    ROUND(AVG(discharge_date::DATE - date_of_admission::DATE), 1) AS avg_stay_days
FROM admissions
GROUP BY medical_condition, admission_type
ORDER BY total_admissions DESC;


