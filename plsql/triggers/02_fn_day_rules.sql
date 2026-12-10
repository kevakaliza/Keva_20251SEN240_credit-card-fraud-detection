-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/02_fn_day_rules.sql
-- Purpose    : Task 2 - decide whether a day is a weekday or a holiday.
--                fn_holiday_name(d)          name of the holiday on day d,
--                                            looked up among the holidays
--                                            of the upcoming month, or NULL
--                fn_day_status(d)            'WEEKDAY' | 'HOLIDAY' | 'ALLOWED'
--                fn_upcoming_holiday_count(d) holidays in the upcoming month
--              "Upcoming month" = from day d (included) up to the same day
--              one month later (excluded): [d, ADD_MONTHS(d, 1)).
--              ADD_MONTHS handles month and year ends: 2026-12-20 -> window
--              ends 2027-01-20 (into the new year); 2027-01-31 -> window ends
--              2027-02-28 (last day of a shorter month).
--              The day name is read with NLS_DATE_LANGUAGE=AMERICAN, so SAT
--              and SUN are found whatever language the session uses.
--              Each function takes the day as a parameter (default SYSDATE),
--              so any date can be tested on any day (Testing question 7).
-- ============================================================================

PROMPT === 02 fn_holiday_name, fn_day_status, fn_upcoming_holiday_count

CREATE OR REPLACE FUNCTION fn_holiday_name (
  p_date IN DATE DEFAULT SYSDATE
) RETURN VARCHAR2
IS
  v_name holidays.holiday_name%TYPE;
BEGIN
  IF p_date IS NULL THEN
    RAISE_APPLICATION_ERROR(-20103, 'A date is required to check for a holiday.');
  END IF;

  SELECT holiday_name
  INTO   v_name
  FROM   holidays
  WHERE  holiday_date = TRUNC(p_date)
  AND    holiday_date >= TRUNC(p_date)                  -- inside the upcoming month
  AND    holiday_date <  ADD_MONTHS(TRUNC(p_date), 1);
  RETURN v_name;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;                                        -- not a holiday
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'fn_holiday_name failed: ' || SQLERRM);
END fn_holiday_name;
/
SHOW ERRORS FUNCTION fn_holiday_name

CREATE OR REPLACE FUNCTION fn_day_status (
  p_date IN DATE DEFAULT SYSDATE
) RETURN VARCHAR2
IS
BEGIN
  IF p_date IS NULL THEN
    RAISE_APPLICATION_ERROR(-20103, 'A date is required to check the day.');
  END IF;

  -- a holiday is checked first: it blocks changes even on a weekend
  IF fn_holiday_name(p_date) IS NOT NULL THEN
    RETURN 'HOLIDAY';
  END IF;

  IF TO_CHAR(p_date, 'DY', 'NLS_DATE_LANGUAGE=AMERICAN') IN ('SAT', 'SUN') THEN
    RETURN 'ALLOWED';
  END IF;

  RETURN 'WEEKDAY';

EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'fn_day_status failed: ' || SQLERRM);
END fn_day_status;
/
SHOW ERRORS FUNCTION fn_day_status

CREATE OR REPLACE FUNCTION fn_upcoming_holiday_count (
  p_date IN DATE DEFAULT SYSDATE
) RETURN NUMBER
IS
  v_count NUMBER;
BEGIN
  IF p_date IS NULL THEN
    RAISE_APPLICATION_ERROR(-20103, 'A date is required to count upcoming holidays.');
  END IF;

  SELECT COUNT(*)
  INTO   v_count
  FROM   holidays
  WHERE  holiday_date >= TRUNC(p_date)
  AND    holiday_date <  ADD_MONTHS(TRUNC(p_date), 1);
  RETURN v_count;

EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'fn_upcoming_holiday_count failed: ' || SQLERRM);
END fn_upcoming_holiday_count;
/
SHOW ERRORS FUNCTION fn_upcoming_holiday_count
