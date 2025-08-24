# Table
SELECT *
FROM City_Of_Boulder.accounts_payable;

# Cleaning the data
#1. Move the objectID to the front. 
ALTER TABLE accounts_payable
MODIFY COLUMN ObjectId INT
FIRST; 

#2. Update and Format the organization_code to 8 digits and department to 3 digits. 
ALTER TABLE accounts_payable
MODIFY COLUMN organization_code VARCHAR(8);

UPDATE accounts_payable
SET organization_code = LPAD(organization_code, 8, '0')
WHERE CHAR_LENGTH(organization_code) < 8;

ALTER TABLE accounts_payable
MODIFY COLUMN department VARCHAR(3);

UPDATE accounts_payable
SET department = LPAD(department, 3, '0')
WHERE CHAR_LENGTH(department) < 3;

#3. Find inconsistency in vendor_name, organization_code,fund,fund_desc, account_description, and object_code.
UPDATE accounts_payable
SET vendor_name = 'CORY MCKAGUE'
WHERE vendor_name = ' CORY MCKAGUE';

#EDA
#1. 
#a. Create a temporary table to exclude accounts that are Non-Procurement-Based.
CREATE TABLE exclusions (	
	account_description VARCHAR(500));
    
INSERT INTO exclusions VALUES
('%Accounts Receivable%'),
('%ACH%'),
('%Benefits:%'),
('%Bond%'),
('%Bonds%'),
('%Capital%'),
('%Cash%'),
('%Coverage%'),
('%Dental%'),
('%Deposits%'),
('%Disability%'),
('%Dog%'),
('%Dues%'),
('%Employee%'),
('%Food:%'),
('%Grants%'),
('%Health%'),
('%HealthCare%'),
('%ICMA%'),
('%Ins Prem%'),
('%Interest%'),
('%Interests%'),
('%Internal%'),
('IRS'),
('%Liability%'),
('%Life%'),
('%Medical%'),
('Medicare'),
('%Overtime%'),
('%Pension%'),
('%Payable%'),
('%Payroll%'),
('%PERA%'),
('%Plan%'),
('%Prepaid Expenses%'),
('%Principal%'),
('%Rebate%'),
('%Rebates%'),
('%Salaries%'),
('%Tax%'),
('%Taxes%'),
('%Vouchers%'),
('%Water & Ditch Assmts:%'),
('401A'),
('457'),
('Accts Rec: General Billing'),
('Admission Chgs & Activity Fees'),
('AR UTB Charges for Svcs'),
('Benefits:Fire RetiremntNewHire'),
('Bulk Water Sales: Hydrants'),
('Business Travel'),
('Citywide Memberships'),
('Clearing Account: P&R Refunds'),
('Clearing Acct: General'),
('Community Share of Colorado'),
('Condo Agreements'),
('Contributions and Donations'),
('Dependent Care'),
('Eco Pass'),
('Empl Training'),
('Enterprise Tech Fund Chgs'),
('Extraordinary Expense'),
('Facility Energy Savings'),
('Federal Withholding Tax'),
('Fleet Replacement'),
('Flood'),
('FPPA Death and Disablity'),
('HSA Savings'),
('Ins Claims: 3rd Party Admin'),
('Inspection'),
('Insurance Purchased Services'),
('Inventory:Postage'),
('John Hancock Ins: LT Care Ins'),
('Lease Income Ponderosa'),
('Legal Guard'),
('Liab Ins Claims: Direct Pay'),
('Lib: Discounts'),
('Lib: Spanish'),
('Lib:Other'),
('Library'),
('LTD'),
('Med Flex Spending Account'),
('Medicare'),
('Misc Charges for Services'),
('Misc Intergovernmental'),
('Misc Revenue Items'),
('Misc Third Party Reimbursments'),
('Miscellaneous Parking Charges'),
('Miscellaneous Revenues'),
('Mt Parks Facilities Rental'),
('NPP Residential Permit'),
('Other Interdept Charges'),
('Other Personnel Expenses'),
('Other Utilities'),
('Parks & Recn Activity Fees'),
('Permit Fees'),
('Pking:Short Term Fees'),
('Prairie Dogs'),
('Property & Casualty Ins Chgs'),
('Pymt In Lieu Affordable Housing'),
('Red Cross'),
('Refunds'),
('Reimbursements'),
('Resident Assistance'),
('Retainage'),
('Retirement'),
('ROW Permit'),
('Sale of Publications/Photocopy'),
('Spec Distr & Other Govt. Grnts'),
('Third Party'),
('Transamerica WH'),
('Transpo Escrow Deposit'),
('Transportation Pass (EcoPass)'),
('Unearned Revenues'),
('United Way'),
('Utility Svc Chgs:Customer Sale'),
('VEBA'),
('Vehicle Sales'),
('Vehicles Rentals & Leases'),
('Volunteer Food'),
('Workers Comp'),
('Youth Corps'),
('Clearing Account:P&R Refunds'),
('Legal & ID Theft'),
('Pymt In Lieu Affordable Housng'),
('Court DMV & OJW Due To State'),
('AR Miscellaneous');

#b. Top Vendors - Who are the city's largest vendors by payment amount and volume in 2024?
SELECT vendor_name, 
ap.department_desc,
SUM(transaction_amount) AS Total_Amount, 
COUNT(vendor_name) AS Total_Volume
FROM accounts_payable ap
WHERE NOT EXISTS (
    SELECT 1
    FROM exclusions e
    WHERE TRIM(ap.account_description) LIKE TRIM(e.account_description)
)
AND vendor_name != 'PCARD ONETIME VENDOR'
AND YEAR(STR_TO_DATE(transaction_date, '%m/%d/%y')) = 2024
GROUP BY ap.vendor_name, ap.department_desc
ORDER BY Total_Amount DESC
LIMIT 5;

#2. Payment Trends – Quarterly totals and vendor_level spend, MoM % Change - overspend only
#a. Quarterly totals and vendor_level spend 
SELECT 
    DATE_FORMAT(STR_TO_DATE(ap.transaction_date,'%m/%d/%y'), '%Y-%m') AS Month,
    ap.vendor_name,
    ap.department_desc,
    SUM(ap.transaction_amount) AS total_procurement_spend
FROM accounts_payable ap
WHERE STR_TO_DATE(ap.transaction_date,'%m/%d/%y') 
      BETWEEN STR_TO_DATE('01/01/24','%m/%d/%y') 
          AND STR_TO_DATE('12/31/24','%m/%d/%y')
  AND NOT EXISTS (
      SELECT 1
      FROM exclusions e
      WHERE TRIM(ap.account_description) LIKE TRIM(e.account_description)
  )
GROUP BY Month, ap.vendor_name, ap.department_desc
ORDER BY Month DESC, total_procurement_spend DESC, ap.vendor_name, ap.department_desc;

#b. MoM% change - postive means spending was increased compared to the previous month / overspend. 
WITH cleaned_data AS (
    SELECT 
        STR_TO_DATE(ap.transaction_date, '%m/%d/%y') AS transaction_date,
        DATE_FORMAT(STR_TO_DATE(ap.transaction_date, '%m/%d/%y'), '%Y-%m') AS month,
        ap.vendor_name,
        ap.department_desc,
        ap.account_description,
        ap.transaction_amount
    FROM accounts_payable ap
    WHERE NOT EXISTS (
        SELECT 1
        FROM exclusions e
        WHERE TRIM(ap.account_description) LIKE TRIM(e.account_description)
    )
),
vendor_monthly_totals AS (
    SELECT 
        month,
        vendor_name,
        department_desc,
        account_description,
        SUM(transaction_amount) AS total_spend
    FROM cleaned_data
    GROUP BY vendor_name, month, department_desc, account_description
),
with_lag AS (
    SELECT 
        month,
        vendor_name,
        department_desc,
        account_description,
        total_spend,
        LAG(total_spend) OVER (PARTITION BY vendor_name ORDER BY month) AS prev_month_spend
    FROM vendor_monthly_totals
)
SELECT 
    month,
    vendor_name,
    department_desc,
    account_description,
    total_spend,
    prev_month_spend,
    ROUND(((total_spend - prev_month_spend) / prev_month_spend), 2) AS MoM_percent_change
FROM with_lag
WHERE month BETWEEN 2023 AND 2024
ORDER BY month DESC, vendor_name;

#c. YoY comparison based on vendor
WITH cleaned_data AS (
    SELECT 
        ap.vendor_name, 
        ap.department_desc,
        STR_TO_DATE(ap.transaction_date, '%m/%d/%y') AS trans_date,
        ap.transaction_amount
    FROM accounts_payable ap
    WHERE NOT EXISTS (
        SELECT 1
        FROM exclusions e
        WHERE TRIM(ap.account_description) LIKE TRIM(e.account_description)
    )
),
labeled_years AS (
    SELECT
        vendor_name,
        department_desc,
        YEAR(trans_date) AS transaction_year,
        transaction_amount
    FROM cleaned_data
    WHERE YEAR(trans_date) IN (2023, 2024)
),
aggregated AS (
    SELECT
        vendor_name,
        department_desc,
        SUM(CASE WHEN transaction_year = 2023 THEN transaction_amount ELSE 0 END) AS spend_2023,
        SUM(CASE WHEN transaction_year = 2024 THEN transaction_amount ELSE 0 END) AS spend_2024
    FROM labeled_years
    GROUP BY vendor_name, department_desc
)
SELECT 
    vendor_name,
    department_desc,
    spend_2023,
    spend_2024,
    ROUND(
        CASE 
            WHEN spend_2023 = 0 THEN NULL
            ELSE ((spend_2024 - spend_2023) / spend_2023) * 100
        END, 2
    ) AS diff_percentage
FROM aggregated
HAVING diff_percentage >= 5
ORDER BY diff_percentage DESC;

#4. Departmental Spend – Which departments spend the most? Any outliers?
SELECT department_desc, SUM(transaction_amount) AS Total_Amount
FROM accounts_payable ap
WHERE NOT EXISTS (
    SELECT 1
    FROM exclusions e
    WHERE TRIM(ap.account_description) LIKE TRIM(e.account_description)
    )
GROUP BY department_desc
ORDER BY Total_Amount DESC
LIMIT 5;

