/*========================================================
  STEP 1: Create Database
  Create a new database to perform Fitbit data analysis
========================================================*/

CREATE DATABASE FitBitAnalysis;


/*========================================================
  STEP 2: Explore Raw Tables
  Checking row counts and understanding dataset structure
========================================================*/

SELECT * FROM [dbo].[DailyActivity];      -- 940 rows
SELECT * FROM [dbo].[HourlyCalories];    -- 22,099 rows
SELECT * FROM [dbo].[SleepDay];          -- 413 rows
SELECT * FROM [dbo].[WeightLogInfo];     -- 67 rows


-- Check number of unique users in each dataset
-- SELECT DISTINCT Id FROM HourlyCalories;  -- 33 users
-- SELECT DISTINCT Id FROM SleepDay;        -- 24 users
-- SELECT DISTINCT Id FROM WeightLogInfo;   -- 8 users
-- SELECT DISTINCT Id FROM DailyActivity    -- 33 users



/*========================================================
  STEP 3: Check Table Metadata
  Used to inspect column datatypes before modifying them
========================================================*/

EXEC sp_help 'dbo.DailyActivity';
EXEC sp_help 'dbo.SleepDay';
EXEC sp_help 'dbo.WeightLogInfo';
EXEC sp_help 'dbo.HourlyCalories';



/*========================================================
  STEP 4: Standardize Date Columns
  Convert all date columns to a consistent datatype
  to ensure accurate joins across tables
========================================================*/

-- Rename ActivityDate to Date in DailyActivity
EXEC sp_rename 
'dbo.DailyActivity.ActivityDate', 
'Date', 
'COLUMN';


-- Convert SleepDay column to DATE datatype
ALTER TABLE dbo.SleepDay
ALTER COLUMN SleepDay DATE;

-- Rename SleepDay column to Date
EXEC sp_rename 
'dbo.SleepDay.SleepDay',
'Date',
'COLUMN';


-- Convert WeightLogInfo Date column to DATE datatype
ALTER TABLE dbo.WeightLogInfo
ALTER COLUMN [Date] DATE;


-- Create Date column in HourlyCalories
ALTER TABLE dbo.HourlyCalories
ADD [Date] DATE;

-- Extract Date from ActivityHour
UPDATE dbo.HourlyCalories
SET [Date] = CAST(ActivityHour AS DATE);

--Create Hour Column in HourlyCalories table
ALTER TABLE HourlyCalories
ADD HourOfDay INT;
UPDATE HourlyCalories
SET HourOfDay = DATEPART(HOUR, ActivityHour);

/*========================================================
  STEP 5: Verify Date Column Consistency
========================================================*/

SELECT 
TABLE_NAME,
COLUMN_NAME,
DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME = 'Date';



/*========================================================
  STEP 6: Create Date Dimension Table
  Used for time-based analysis (weekday, month etc.)
========================================================*/

CREATE TABLE DimDate
(
    Id INT,
    [Date] DATE PRIMARY KEY,
    DateLongDescription VARCHAR(50),
    DayShortName VARCHAR(10),
    MonthShortName VARCHAR(10),
    CalendarDay INT,
    CalendarWeek INT,
    CalendarDayInWeek INT,
    CalendarMonth INT,
    CalendarDayInMonth INT,
    CalendarQuarter INT,
    CalendarDayInQuarter INT,
    CalendarYear INT,
    FiscalDay INT,
    FiscalWeek INT,
    FiscalWeekStartDateId INT,
    FiscalWeekEndDateId INT,
    FiscalDayInWeek INT,
    FiscalMonth INT,
    FiscalDayInMonth INT,
    FiscalQuarter INT,
    FiscalQuarterStartDateId INT,
    FiscalQuarterEndDateId INT,
    FiscalDayInQuarter INT,
    FiscalYear INT,
    FiscalYearStartDateId INT,
    FiscalYearEndDateId INT
);



/*========================================================
  STEP 7: Data Cleaning – Detect NULL Values
  Identify missing values in important columns
========================================================*/

-- Daily Activity NULL check
SELECT 
COUNT(*) AS TotalRows,
SUM(CASE WHEN TotalSteps IS NULL THEN 1 ELSE 0 END) AS NullSteps,
SUM(CASE WHEN TotalDistance IS NULL THEN 1 ELSE 0 END) AS NullDistance,
SUM(CASE WHEN Calories IS NULL THEN 1 ELSE 0 END) AS NullCalories
FROM DailyActivity;


-- Hourly Calories NULL check
SELECT 
COUNT(*) AS TotalRows,
SUM(CASE WHEN Calories IS NULL THEN 1 ELSE 0 END) AS NullCalories
FROM HourlyCalories;


-- Sleep Data NULL check
SELECT 
COUNT(*) AS TotalRows,
SUM(CASE WHEN TotalMinutesAsleep IS NULL THEN 1 ELSE 0 END) AS NullSleep,
SUM(CASE WHEN TotalTimeInBed IS NULL THEN 1 ELSE 0 END) AS NullBed
FROM SleepDay;


-- Weight Data NULL check
SELECT 
COUNT(*) AS TotalRows,
SUM(CASE WHEN WeightKg IS NULL THEN 1 ELSE 0 END) AS NullWeight,
SUM(CASE WHEN BMI IS NULL THEN 1 ELSE 0 END) AS NullBMI,
SUM(CASE WHEN Fat IS NULL THEN 1 ELSE 0 END) AS NullFat
FROM WeightLogInfo;

-- Note: Fat column has 65 NULL values (handled later after merging)



/*========================================================
  STEP 8: Detect Duplicate Records
========================================================*/

-- DailyActivity duplicates
SELECT *,
COUNT(*) AS DuplicateCount
FROM DailyActivity
GROUP BY 
Id,
[Date],
TotalSteps,
TotalDistance,
TrackerDistance,
LoggedActivitiesDistance,
VeryActiveDistance,
ModeratelyActiveDistance,
LightActiveDistance,
SedentaryActiveDistance,
VeryActiveMinutes,
FairlyActiveMinutes,
LightlyActiveMinutes,
SedentaryMinutes,
Calories
HAVING COUNT(*) > 1;

-- Result: No duplicates found



-- SleepDay duplicates
SELECT 
Id,
[Date],
TotalSleepRecords,
TotalMinutesAsleep,
TotalTimeInBed,
COUNT(*) AS DuplicateCount
FROM SleepDay
GROUP BY 
Id,
Date,
TotalSleepRecords,
TotalMinutesAsleep,
TotalTimeInBed
HAVING COUNT(*) > 1;

-- Result: 6 duplicate rows found



/*========================================================
  STEP 9: Remove Duplicate Records
========================================================*/

WITH DuplicateCTE AS
(
SELECT *,
ROW_NUMBER() OVER(
PARTITION BY 
Id,
Date,
TotalSleepRecords,
TotalMinutesAsleep,
TotalTimeInBed
ORDER BY Id
) AS RowNum
FROM SleepDay
)

DELETE FROM DuplicateCTE
WHERE RowNum > 1;

-- Result: Duplicate rows removed



/*========================================================
  STEP 10: Check Remaining Tables for Duplicates
========================================================*/

-- HourlyCalories duplicates
SELECT 
Id,
Date,
ActivityHour,
Calories,
COUNT(*) AS DuplicateCount
FROM HourlyCalories
GROUP BY 
Id,
Date,
ActivityHour,
Calories
HAVING COUNT(*) > 1;

-- Result: No duplicates



-- WeightLogInfo duplicates
SELECT 
Id,
Date,
WeightKg,
BMI,
Fat,
isManualReport,
LogId,
COUNT(*) AS DuplicateCount
FROM WeightLogInfo
GROUP BY 
Id,
Date,
WeightKg,
BMI,
Fat,
isManualReport,
LogId
HAVING COUNT(*) > 1;

-- Result: No duplicates



/*========================================================
  STEP 11: Create Primary Keys
  Ensures row uniqueness and improves join performance
========================================================*/

ALTER TABLE DailyActivity
ADD CONSTRAINT PK_DailyActivity
PRIMARY KEY (Id, [Date]);


ALTER TABLE SleepDay
ADD CONSTRAINT PK_SleepDay
PRIMARY KEY (Id, [Date]);


ALTER TABLE WeightLogInfo
ADD CONSTRAINT PK_WeightLogInfo
PRIMARY KEY (Id,[Date]);


ALTER TABLE HourlyCalories
ADD CONSTRAINT PK_HourlyCalories
PRIMARY KEY (Id, ActivityHour);



/*========================================================
  STEP 12: Merge Tables Using Joins
  Create a unified analytical dataset
========================================================*/

SELECT
    a.Id,
    a.Date,
    d.DayShortName,

    -- Activity metrics
    a.TotalSteps,
    a.TotalDistance,
    a.TrackerDistance,
    a.LoggedActivitiesDistance,
    a.VeryActiveDistance,
    a.ModeratelyActiveDistance,
    a.LightActiveDistance,
    a.SedentaryActiveDistance,

    -- Activity duration metrics
    a.VeryActiveMinutes,
    a.FairlyActiveMinutes,
    a.LightlyActiveMinutes,
    a.SedentaryMinutes,

    -- Calories burned
    a.Calories,

    -- Sleep metrics
    s.TotalSleepRecords,
    s.TotalMinutesAsleep,
    s.TotalTimeInBed,

    -- Weight and health metrics
    w.WeightKg,
    w.WeightPounds,
    w.BMI,
    w.Fat,
    w.IsManualReport

INTO UserFitnessSummary

FROM DailyActivity a

LEFT JOIN SleepDay s
    ON a.Id = s.Id
    AND a.Date = s.Date

LEFT JOIN WeightLogInfo w
    ON a.Id = w.Id
    AND a.Date = w.Date

LEFT JOIN DimDate d
    ON a.Date = d.Date;



/*========================================================
  STEP 13: Handle NULLs After Joins
  Create indicator columns showing whether data was tracked
========================================================*/

-- Sleep tracking indicator
ALTER TABLE UserFitnessSummary
ADD SleepTracked BIT;

UPDATE UserFitnessSummary
SET SleepTracked =
CASE
    WHEN TotalMinutesAsleep IS NULL THEN 0
    ELSE 1
END;


-- Weight tracking indicator
ALTER TABLE UserFitnessSummary
ADD WeightTracked BIT;

UPDATE UserFitnessSummary
SET WeightTracked =
CASE
    WHEN WeightKg IS NULL THEN 0
    ELSE 1
END;


-- Body fat tracking indicator
ALTER TABLE UserFitnessSummary
ADD FatRecorded BIT;

UPDATE UserFitnessSummary
SET FatRecorded =
CASE
    WHEN Fat IS NULL THEN 0
    ELSE 1
END;



/*========================================================
  STEP 14: Feature Engineering
  Create additional analytical features for behavior analysis
========================================================*/

-- Activity Level Classification
ALTER TABLE UserFitnessSummary
ADD ActivityLevel VARCHAR(20);

UPDATE UserFitnessSummary
SET ActivityLevel =
CASE
    WHEN TotalSteps < 5000 THEN 'Sedentary'
    WHEN TotalSteps BETWEEN 5000 AND 7499 THEN 'Low Active'
    WHEN TotalSteps BETWEEN 7500 AND 9999 THEN 'Moderately Active'
    WHEN TotalSteps >= 10000 THEN 'Very Active'
END;



-- Sleep Efficiency (Sleep quality metric)
ALTER TABLE UserFitnessSummary
ADD SleepEfficiency FLOAT;

UPDATE UserFitnessSummary
SET SleepEfficiency =
CAST(TotalMinutesAsleep AS FLOAT) / TotalTimeInBed
WHERE TotalTimeInBed IS NOT NULL AND TotalTimeInBed > 0;



-- Total Active Minutes
ALTER TABLE UserFitnessSummary
ADD TotalActiveMinutes INT;

UPDATE UserFitnessSummary
SET TotalActiveMinutes =
VeryActiveMinutes + FairlyActiveMinutes + LightlyActiveMinutes;



-- BMI Category Classification
ALTER TABLE UserFitnessSummary
ADD BMICategory VARCHAR(20);

UPDATE UserFitnessSummary
SET BMICategory =
CASE
    WHEN BMI < 18.5 THEN 'Underweight'
    WHEN BMI BETWEEN 18.5 AND 24.9 THEN 'Normal'
    WHEN BMI BETWEEN 25 AND 29.9 THEN 'Overweight'
    WHEN BMI >= 30 THEN 'Obese'
END
WHERE BMI IS NOT NULL;



-- Sleep Duration Category
ALTER TABLE UserFitnessSummary
ADD SleepCategory VARCHAR(20);

UPDATE UserFitnessSummary
SET SleepCategory =
CASE
    WHEN TotalMinutesAsleep < 360 THEN 'Poor Sleep'
    WHEN TotalMinutesAsleep BETWEEN 360 AND 480 THEN 'Normal Sleep'
    WHEN TotalMinutesAsleep > 480 THEN 'Good Sleep'
END
WHERE TotalMinutesAsleep IS NOT NULL;


/*========================================================
  STEP 15: Exploratory Data Analysis
========================================================*/

--User Engagement Overview--

--Total unique users in the dataset 
SELECT 
COUNT(DISTINCT Id) AS TotalUsers
FROM UserFitnessSummary;

--Number of days each user tracked activity 
SELECT 
Id,
COUNT(Date) AS TrackingDays
FROM UserFitnessSummary
GROUP BY Id
ORDER BY TrackingDays DESC;

--Activity Behavior Analysis--

--Average steps across all users
SELECT 
AVG(TotalSteps) AS AvgDailySteps
FROM UserFitnessSummary;

--Identify which days users are most active
SELECT 
DayShortName,
AVG(TotalSteps) AS AvgSteps
FROM UserFitnessSummary
GROUP BY DayShortName
ORDER BY AvgSteps DESC;

--Percentage of users in each activity category
SELECT 
ActivityLevel,
COUNT(Distinct ID) AS UserCount
FROM UserFitnessSummary
GROUP BY ActivityLevel
ORDER BY UserCount DESC;

--Activity Minutes Analysis--

--Average activity minutes by type
SELECT
AVG(VeryActiveMinutes) AS AvgVeryActive,
AVG(FairlyActiveMinutes) AS AvgFairlyActive,
AVG(LightlyActiveMinutes) AS AvgLightlyActive,
AVG(SedentaryMinutes) AS AvgSedentary
FROM UserFitnessSummary;

--Compare active time vs sedentary time
SELECT
AVG(TotalActiveMinutes) AS AvgActiveMinutes,
AVG(SedentaryMinutes) AS AvgSedentaryMinutes
FROM UserFitnessSummary;

--Sleep Behavior Analysis--

--Average sleep duration of users 
SELECT
AVG(TotalMinutesAsleep) AS AvgSleepMinutes
FROM UserFitnessSummary
WHERE SleepTracked = 1;

--Distribution of sleep quality categories
SELECT
SleepCategory,
COUNT(Distinct ID) AS CountUsers
FROM UserFitnessSummary
WHERE SleepCategory IS NOT NULL
GROUP BY SleepCategory
ORDER BY CountUsers DESC;

--Average sleep efficiency 
SELECT
AVG(SleepEfficiency) AS AvgSleepEfficiency
FROM UserFitnessSummary
WHERE SleepEfficiency IS NOT NULL;

--Sleep vs Activity Relationship--

--Compare steps taken by sleep category
SELECT
SleepCategory,
AVG(TotalSteps) AS AvgSteps
FROM UserFitnessSummary
WHERE SleepCategory IS NOT NULL
GROUP BY SleepCategory
ORDER BY AvgSteps DESC;

--Calories Burn Analysis--

--Average calories burned daily
SELECT
AVG(Calories) AS AvgCaloriesBurned
FROM UserFitnessSummary;

--Compare calories burned across activity levels
SELECT
ActivityLevel,
AVG(Calories) AS AvgCalories
FROM UserFitnessSummary
GROUP BY ActivityLevel
ORDER BY AvgCalories DESC;

--BMI & Health Analysis--

--Distribution of BMI categories
SELECT
BMICategory,
COUNT(Distinct ID) AS Users
FROM UserFitnessSummary
WHERE BMICategory IS NOT NULL
GROUP BY BMICategory
ORDER BY Users DESC;

--Relationship between activity level and BMI
SELECT
ActivityLevel,
AVG(BMI) AS AvgBMI
FROM UserFitnessSummary
WHERE BMI IS NOT NULL
GROUP BY ActivityLevel
ORDER BY AvgBMI;

--Weight Tracking Behavior--

--How many users track their weight
SELECT
WeightTracked,
COUNT(distinct id) AS CountUsers
FROM UserFitnessSummary
GROUP BY WeightTracked;

--Sleep Tracking Behavior--

--How many users track sleep
SELECT
SleepTracked,
COUNT(distinct id) AS CountUsers
FROM UserFitnessSummary
GROUP BY SleepTracked;

--More Active Users--

--Top users based on total steps
SELECT
Id,
SUM(TotalSteps) AS TotalSteps
FROM UserFitnessSummary
GROUP BY Id
ORDER BY TotalSteps DESC;

--Relationship between steps and calories burned--

SELECT
AVG(TotalSteps) AS AvgSteps,
AVG(Calories) AS AvgCalories
FROM UserFitnessSummary;

--Do active users sleep better?--

SELECT
ActivityLevel,
AVG(TotalMinutesAsleep) AS AvgSleepMinutes
FROM UserFitnessSummary
WHERE TotalMinutesAsleep IS NOT NULL
GROUP BY ActivityLevel;

--Activity differences by day of week--

SELECT
DayShortName,
AVG(TotalSteps) AS AvgSteps,
AVG(Calories) AS AvgCalories
FROM UserFitnessSummary
GROUP BY DayShortName
ORDER BY AvgSteps DESC;

--Does sleep affect energy expenditure--

SELECT
SleepCategory,
AVG(Calories) AS AvgCalories
FROM UserFitnessSummary
WHERE SleepCategory IS NOT NULL
GROUP BY SleepCategory;

--Percentage of users using different tracking features--

SELECT
SUM(CASE WHEN SleepTracked = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS SleepTrackingPercent,
SUM(CASE WHEN WeightTracked = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS WeightTrackingPercent
FROM UserFitnessSummary;