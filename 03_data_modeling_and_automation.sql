-- STEP 1: Create and populate dim_patients(3NF)
CREATE TABLE dim_patients(
patient_key SERIAL PRIMARY KEY,
original_patient_id TEXT,
patient_name TEXT,
age INT,
gender TEXT
);

INSERT INTO dim_patients(original_patient_id,patient_name,age,gender)
SELECT DISTINCT original_patient_id,patient_name,age,gender
FROM clean_clinic_appointments;

--STEP 2: Create and populate dim_doctors(3NF)
CREATE TABLE dim_doctors(
doctor_id SERIAL PRIMARY KEY,
doctor_name TEXT,
department TEXT
);

INSERT INTO dim_doctors(doctor_name ,department)
SELECT DISTINCT doctor_name,department
FROM clean_clinic_appointments;

--STEP 3:  Create and populate fact_appointments wth Foreign Keys
CREATE TABLE fact_appointments(
appointment_id INT PRIMARY KEY,
patient_key INT REFERENCES dim_patients(patient_key),
doctor_id INT REFERENCES dim_doctors(doctor_id),
appointment_date DATE,
booking_date DATE,
billing_amount NUMERIC(10,2),
currency TEXT,
follow_up_required TEXT
);

INSERT INTO fact_appointments
(appointment_id,patient_key,doctor_id,appointment_date,booking_date,billing_amount,currency,
follow_up_required)
SELECT c.appointment_id,p.patient_key,d.doctor_id,c.appointment_date,c.booking_date,
c.billing_amount,c.currency,c.follow_up_required FROM clean_clinic_appointments AS c JOIN 
dim_patients AS p ON c.original_patient_id IS NOT DISTINCT FROM p.original_patient_id
AND c.patient_name IS NOT DISTINCT FROM p.patient_name
AND  c.age IS NOT DISTINCT FROM p.age
AND  c.gender IS NOT DISTINCT FROM p.gender
JOIN dim_doctors AS d ON 
c.doctor_name IS NOT DISTINCT FROM d.doctor_name
AND c.department IS NOT DISTINCT FROM d.department;

--STEP 4A: Create  row-level detailed VIEW joining the 3NF
CREATE OR REPLACE VIEW vw_clinic_appointment_details AS
SELECT f.appointment_id,p.patient_key,p.original_patient_id,p.patient_name,p.age,p.gender,
d.doctor_id, d.doctor_name,d.department,f.appointment_date,f.booking_date,f.billing_amount,
f.currency,f.follow_up_required FROM fact_appointments AS f INNER JOIN dim_patients AS p ON
f.patient_key = p.patient_key INNER JOIN dim_doctors AS d ON f.doctor_id = d.doctor_id;

--STEP 4B: Create department-level KPI summary VIEW 
CREATE OR REPLACE VIEW vw_clinic_executive_summary AS SELECT department,COUNT(
appointment_id) AS total_appointments,SUM(billing_amount) AS total_revenue,
ROUND(AVG(billing_amount),2) AS avg_bill,
ROUND(AVG(appointment_date - booking_date),1) AS avg_lead_days,
COUNT(*) FILTER (WHERE follow_up_required = 'Yes')AS pending_follow_ups
FROM vw_clinic_appointment_details GROUP BY department;

--STEP 5A: Data Integrity Check - Find Doctors with zero recorded appointments
SELECT d.doctor_id,d.doctor_name,d.department FROM dim_doctors AS d
LEFT JOIN fact_appointments AS f ON d.doctor_id = f.doctor_id WHERE 
f.appointment_id IS NULL;

--STEP 5B: Self-Join - Find unique doctor pairs working in the same department
SELECT d1.department,d1.doctor_name AS doctor_1, d2.doctor_name AS doctor_2 
FROM dim_doctors AS d1  JOIN dim_doctors AS d2 ON d1.department = d2.department
 WHERE d1.doctor_id < d2.doctor_id;

--STEP 6: Stored Procedure to validate and book a new appointment across 3NF tables
CREATE OR REPLACE PROCEDURE sp_book_appointment(
p_appt_id INT, 
p_orig_patient_id TEXT,
p_patient_name TEXT,
p_age INT,
p_gender TEXT,
p_doctor_id INT,
p_appt_date DATE,
p_booking_date DATE,
p_billing_amount NUMERIC,
p_currency TEXT,
p_follow_up TEXT DEFAULT 'No'
)
LANGUAGE plpgsql
AS $$
DECLARE v_patient_key INT;
BEGIN
IF NOT EXISTS(SELECT 1 FROM dim_doctors WHERE doctor_id = p_doctor_id)
THEN RAISE EXCEPTION 'Doctor ID % not found', p_doctor_id;
END IF;
IF p_booking_date > p_appt_date THEN  RAISE EXCEPTION 'Booking date cannot be after
appointment date';
END IF;
IF p_billing_amount < 0 THEN
RAISE EXCEPTION 'Billing amount cannot be negative';
END IF;

SELECT patient_key INTO v_patient_key FROM dim_patients WHERE original_patient_id
IS NOT DISTINCT FROM p_orig_patient_id
AND patient_name IS NOT DISTINCT FROM p_patient_name
AND age IS NOT DISTINCT FROM p_age
AND gender IS NOT DISTINCT FROM p_gender
LIMIT 1;

IF v_patient_key IS NULL THEN 
INSERT INTO dim_patients(original_patient_id,patient_name,age,gender)
VALUES( p_orig_patient_id, p_patient_name, p_age,p_gender)
RETURNING patient_key INTO v_patient_key;
END IF;

INSERT INTO fact_appointments(appointment_id,
patient_key,
doctor_id,
appointment_date,
booking_date,
billing_amount,
currency,
follow_up_required)
VALUES( p_appt_id, v_patient_key,p_doctor_id,
p_appt_date,
p_booking_date,
p_billing_amount,
p_currency,
p_follow_up 
);
END;
$$;





























