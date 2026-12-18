 /* 1. Find total appointments, total revenue, and average bill for each department, ordered
 from highest to lowest appointments */
 SELECT department,COUNT(appointment_id)AS total_appointments,
 SUM(billing_amount) AS total_billing_amount,
 ROUND(AVG(billing_amount),2)  AS average_billing_amount FROM
 clean_clinic_appointments
 GROUP BY department ORDER BY total_appointments DESC; 

/*2. Identify the highest revenue-generating doctor(s) within each department*/
WITH doctor_revenue AS(
SELECT department, doctor_name, SUM(billing_amount) AS total_revenue FROM 
clean_clinic_appointments GROUP BY department, doctor_name
), 
top_doctor AS(
SELECT department, doctor_name,total_revenue, DENSE_RANK()
OVER(PARTITION BY department ORDER BY total_revenue DESC NULLS LAST)
AS dept_rank FROM doctor_revenue
)
SELECT  department, doctor_name,total_revenue, dept_rank
FROM top_doctor WHERE 
dept_rank = 1;

/* 3. Calculate total appointments, follow-up rate (%) by department, ordered from highest to
lowest follow-up rate */ 
SELECT department, COUNT(*) AS total_appointments, 
COUNT(CASE
          WHEN follow_up_required = 'Yes' THEN 1 
		  END) AS follow_up_count,
		  ROUND((SUM(CASE WHEN follow_up_required = 'Yes' THEN 1 ELSE 0 END)*100.0)/COUNT(*),2)
		  AS follow_up_rate_pct 
FROM 
clean_clinic_appointments GROUP BY department ORDER BY follow_up_rate_pct DESC;

/* 4. Calculate the average waiting days (lead time) between booking date and appointment date
 for each department, ordered to longest to shortest wait time */
 SELECT department, ROUND(AVG(appointment_date - booking_date),2) AS 
 avg_waiting_days from clean_clinic_appointments GROUP BY
 department ORDER BY avg_waiting_days DESC; 
 
/* 5. Calculate monthly appointment counts and month-over-month (MoM) percentage growth */
WITH mom AS(
SELECT COUNT(*) AS total_appointments,TO_CHAR(appointment_date,'YYYY-MM')AS
appointment_month 
FROM clean_clinic_appointments GROUP
BY TO_CHAR(appointment_date,'YYYY-MM')
),
lag_ AS( SELECT appointment_month,total_appointments, LAG(total_appointments)
OVER(ORDER BY appointment_month) AS prev_month_appointments FROM moM)
SELECT appointment_month,total_appointments,prev_month_appointments,
ROUND(((total_appointments
-  prev_month_appointments)*100.0)/prev_month_appointments,2) AS mom_growth_pct FROM
lag_;

/* 6. Calculate monthly revenue and the cumulative (running) total revenue over time */
WITH total AS(
SELECT TO_CHAR(appointment_date,'YYYY-MM')AS
appointment_month, SUM(billing_amount) AS monthly_revenue FROM clean_clinic_appointments
GROUP BY  TO_CHAR(appointment_date,'YYYY-MM') ORDER BY appointment_month)
SELECT appointment_month, monthly_revenue, SUM(monthly_revenue) 
OVER(ORDER BY appointment_month) AS cumulative_revenue FROM total;

/* 7. Identify high-value appointments where the billing amount exceeds the average billing
amount of that specific department, ordered from highest to lowest bill */
SELECT appointment_id,patient_name, department, doctor_name, billing_amount FROM
clean_clinic_appointments as c1
WHERE c1.billing_amount > 
(SELECT AVG(c2.billing_amount) FROM clean_clinic_appointments as c2
WHERE c2.department = c1.department)ORDER BY
c1.billing_amount DESC;

/* 8. How do total appointments and average blling amount vary across different booking lead-
time tiers(Same-Day, Within 1 Week, 1-4 Weeks, and Over 1 Month)? */
WITH tiers AS(
SELECT billing_amount, CASE
            WHEN appointment_date - booking_date = 0
			THEN 'Same Day'
			 WHEN appointment_date - booking_date BETWEEN 1 AND 7
			THEN 'Within 1 Week'
			 WHEN appointment_date - booking_date BETWEEN 8 AND 30
			THEN '1-4 Weeks'
			ELSE 'Over 1 month' END AS booking_tiers
 FROM clean_clinic_appointments)
SELECT booking_tiers,
COUNT(*)AS total_appointments, ROUND(AVG(billing_amount),2) AS avg_billing_amount
 FROM tiers
GROUP BY booking_tiers;

/* 9. Which days of week experience the highest appointment volume and total revenue, ordered 
chronologcally from Sunday to Saturday? */
SELECT TO_CHAR(appointment_date,'Day') AS days_of_week, COUNT(*) AS total_appointments,
SUM(billing_amount) AS total_revenue, EXTRACT('DOW' FROM appointment_date) AS dow
FROM  clean_clinic_appointments GROUP BY 
EXTRACT('DOW' FROM appointment_date),TO_CHAR(appointment_date,'Day')
ORDER BY dow;

/* Combine two data audit checks into a single summary report:
Count of appointments with missing (NULL) billing amounts,and 
Count of appointments where booking_date occurred after appointment_date */
SELECT 'Missing Billing Amount ' AS check_type, COUNT(*) AS issue_count
FROM clean_clinic_appointments WHERE billing_amount
IS NULL
UNION ALL 
SELECT 'Invalid Booking Date' AS check_type, COUNT(*) AS issue_count
FROM clean_clinic_appointments 
WHERE booking_date > appointment_date;


  
  