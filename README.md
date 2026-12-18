# Clinic Appointments SQL Project (PostgreSQL)

This project takes a 1,000-row practice clinic appointments CSV in PostgreSQL 18 and walks through staging, profiling, cleaning, indexing, business analysis, 3NF normalization, reporting views, join checks, and a PL/pgSQL booking procedure.

## Dataset
- 1,000 synthetic/practice appointment rows (no real patient data), imported into a text-only staging table (`raw_clinic_appointments`) so mixed formats load without failing.
- Columns: `patient_id`, `patient_name`, `age`, `gender`, `appointment_date`, `booking_date`, `doctor`, `department`, `billing_amount`, and `follow_up_required`.

## Files

### 1. `01_data_cleaning.sql`
- Creates the `clinic_sql_project` database and `raw_clinic_appointments` staging table (STEP 1), then loads the CSV with `COPY ... DELIMITER ',' CSV HEADER` (STEP 2).
- Profiles repeated `patient_id` values (`GROUP BY patient_id HAVING COUNT(*) > 1`), exact duplicate rows, sample repeated ID rows (`patient_id = '1068'`), distinct genders, date patterns, departments, follow-up values, ages, and billing prefixes using `LEFT(billing_amount, 2)` (STEP 3).
- Builds `clean_clinic_appointments` with 1,000 rows (STEP 4):
  - Generates `appointment_id` via `ROW_NUMBER() OVER (ORDER BY patient_id, appointment_date)` because raw `patient_id` repeated across different patient rows, and keeps the raw value in `original_patient_id`.
  - Cleans `patient_name` with `INITCAP(TRIM(patient_name))`, casts `age` to `INT`, and trims `department`.
  - Maps `gender` (`Male`, `male`, `M`, `m`, `1` to `'Male'`; `Female`, `female`, `F`, `f`, `0` to `'Female'`; else `'Unknown'`) and `follow_up_required` (`Yes`, `Y`, `yes`, `y`, `1` to `'Yes'`; else `'No'`).
  - Parses four string date patterns (`YYYY/MM/DD`, `MM/DD/YYYY`, `DD-Mon-YYYY`, and `Month DD, YY`) into `DATE` for both `appointment_date` and `booking_date` using `CASE` and `TO_DATE`.
  - Removes inconsistent prefixes (`Mr.`, `Ms.`, `Mrs.`, `Dr.`) from `doctor` with case-insensitive `REGEXP_REPLACE` and adds `'Dr. '` in `doctor_name`.
  - Extracts currency symbols (`$`, `Rs`, `£`, `€` to `USD`, `INR`, `GBP`, `EUR`, else `Unknown`) into `currency`, then strips non-numeric characters with `REGEXP_REPLACE(billing_amount, '[^0-9.]', '', 'g')::NUMERIC(10,2)`.
- Checks for hidden duplicates across all cleaned columns (`HAVING COUNT(*) > 1`) and negative bills (`WHERE billing_amount < 0`) (STEP 5).
- Adds `PRIMARY KEY (appointment_id)` (STEP 6) and creates indexes `idx_clinic_department` and `idx_clinic_app_date` (STEP 7).

### 2. `02_business_analysis.sql`
- Answers 10 business questions on appointment counts, department demand, billing totals, and booking lead days.
- Runs a `UNION ALL` data audit (`Missing Billing Amount: 50`, `Invalid Booking Date: 0`).

### 3. `03_data_modeling_and_automation.sql`
- Splits `clean_clinic_appointments` into three 3NF tables linked by Foreign Keys: `dim_patients` (1,000 rows, surrogate `SERIAL` `patient_key`), `dim_doctors` (999 rows, `doctor_id` PK), and `fact_appointments` (1,000 rows, `appointment_id` PK).
- Creates `vw_clinic_appointment_details` (rejoined reporting view) and `vw_clinic_executive_summary` (summary metrics including pending follow-ups and booking lead days).
- Runs a `LEFT JOIN` check (`WHERE f.appointment_id IS NULL`) for doctors without appointments, and a `SELF JOIN` on `dim_doctors` (`ON d1.department = d2.department WHERE d1.doctor_id < d2.doctor_id`) returning 124,884 unique same-department doctor pairs.
- Defines `sp_book_appointment` in PL/pgSQL: checks `p_doctor_id` exists in `dim_doctors` (`NOT EXISTS (SELECT 1 ...)`), blocks `p_booking_date > p_appt_date` and `p_billing_amount < 0` with `RAISE EXCEPTION`, looks up existing patients with `IS NOT DISTINCT FROM` and `LIMIT 1`, inserts new patients using `RETURNING patient_key INTO v_patient_key`, and inserts the booking into `fact_appointments`.

## How to Run
1. Open pgAdmin 4 on PostgreSQL 18 and update the local CSV path inside `COPY raw_clinic_appointments`.
2. Run `01_data_cleaning.sql`, then `02_business_analysis.sql`, then `03_data_modeling_and_automation.sql`.
3. Use `CALL sp_book_appointment(...)` to validate and save a new booking.

## Tools
- PostgreSQL 18, PL/pgSQL, pgAdmin 4
