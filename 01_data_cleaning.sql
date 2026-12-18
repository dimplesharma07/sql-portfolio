--STEP 1: Database & Raw Table Creation
CREATE DATABASE clinic_sql_project;

CREATE TABLE raw_clinic_appointments(
patient_id text,
patient_name text,
age text,
gender text,
appointment_date text,
booking_date text,
doctor text,
department text,
billing_amount text,
follow_up_required text
);

--STEP 2: Load Raw CSV Data into Staging Table 
COPY raw_clinic_appointments
FROM 'C:\Users\Public\Documents\messy_clinic_appointments.csv'
DELIMITER ','
CSV HEADER;

SELECT * FROM raw_clinic_appointments;

--STEP 3: Data Profiling(Checking Duplicates, Nulls & Inconsistent Formats)
SELECT patient_id, COUNT(*) FROM raw_clinic_appointments GROUP BY patient_id HAVING 
COUNT(*)>1;

SELECT patient_id,patient_name,age,department,gender,follow_up_required,doctor,billing_amount,
appointment_date,booking_date,count(*)
FROM raw_clinic_appointments
GROUP BY patient_id,patient_name,age,department,gender,follow_up_required,doctor,billing_amount,
appointment_date,booking_date HAVING COUNT(*)>1;

SELECT * FROM raw_clinic_appointments WHERE patient_id = '1068';

SELECT gender, COUNT(*) FROM raw_clinic_appointments GROUP BY gender;

SELECT DISTINCT appointment_date FROM raw_clinic_appointments LIMIT 30;

SELECT department, COUNT(*) FROM raw_clinic_appointments GROUP BY department;

SELECT follow_up_required, COUNT(*) FROM raw_clinic_appointments GROUP BY follow_up_required;

SELECT age, COUNT(*) FROM raw_clinic_appointments GROUP BY age ORDER BY age;

SELECT DISTINCT LEFT(billing_amount,2) FROM raw_clinic_appointments;

--STEP 4: Data Cleaning & Standardization

CREATE TABLE clean_clinic_appointments as 
SELECT 
      ROW_NUMBER() OVER(ORDER BY patient_id,appointment_date) AS appointment_id,
	  patient_id as original_patient_id,
	  INITCAP(TRIM(patient_name)) AS patient_name,
	  age::INT AS age,
       CASE 
	   WHEN TRIM(gender) IN('Male','male','M','m','1')
	   THEN 'Male'
	   WHEN gender IN('Female','female','F','f','0')
	    THEN 'Female'
		ELSE 'Unknown'
		end as Gender,
 CASE 
	      WHEN appointment_date LIKE '____/__/__' THEN TO_DATE(appointment_date,'YYYY/MM/DD')
	      WHEN appointment_date LIKE '__/__/____' THEN TO_DATE(appointment_date,'MM/DD/YYYY')
		  WHEN appointment_date LIKE '__-___-____' THEN TO_DATE(appointment_date,'DD-Mon-YYYY')
		  ELSE TO_DATE(appointment_date, 'Month DD,YY')
		  END AS appointment_date,
CASE 
	      WHEN booking_date LIKE '____/__/__' THEN TO_DATE(booking_date,'YYYY/MM/DD')
	      WHEN booking_date LIKE '__/__/____' THEN TO_DATE(booking_date,'MM/DD/YYYY')
		  WHEN booking_date LIKE '__-___-____' THEN TO_DATE(booking_date,'DD-Mon-YYYY')
		  ELSE TO_DATE(booking_date, 'Month DD,YY')
		  END AS booking_date,
		  'Dr. ' ||  trim(REGEXP_REPLACE(doctor,'^(Mr\.|Ms\.|Mrs\.|Dr\.)\s*','','i')) 
		  as doctor_name, TRIM(department) AS department,
	CASE 
	     WHEN billing_amount LIKE '$%' THEN 'USD'
		 WHEN billing_amount LIKE 'Rs%' THEN 'INR'
		 WHEN billing_amount LIKE '£%' THEN 'GBP'
		 WHEN billing_amount LIKE '€%' THEN 'EUR'
		 ELSE 'Unknown'
	END AS currency,
	REGEXP_REPLACE(billing_amount,'[^0-9.]','','g')::NUMERIC(10,2) AS billing_amount,
	CASE 
	   WHEN  TRIM(follow_up_required) IN('Yes','Y','yes','y','1')
	   THEN 'Yes'
	   else 'No'
	   end as follow_up_required
	FROM  raw_clinic_appointments;
	
--STEP 5: Post-Cleaning Data Validation & Quality Checks

--5.1 Check for hidden duplicate records after standardization
SELECT patient_name,age,department,gender,follow_up_required,doctor_name,billing_amount,
appointment_date,booking_date,currency,original_patient_id,count(*)
FROM clean_clinic_appointments
GROUP BY patient_name,age,department,gender,follow_up_required,doctor_name,billing_amount,
appointment_date,booking_date,currency,original_patient_id HAVING COUNT(*)>1;

--5.2 Verify no negative billing amounts exist 
SELECT COUNT(*) AS negative_bills FROM clean_clinic_appointments WHERE billing_amount<0;
 
-- STEP 6: Add Primary Key Constraint
 ALTER TABLE clean_clinic_appointments ADD PRIMARY KEY(appointment_id);
 
--STEP 7: Create Performance Indexes  
CREATE INDEX idx_clinic_department ON clean_clinic_appointments(department);
CREATE INDEX idx_clinic_app_date ON clean_clinic_appointments(appointment_date);

