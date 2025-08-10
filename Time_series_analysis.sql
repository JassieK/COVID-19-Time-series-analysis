CREATE TABLE covid_cases (
    country_region TEXT,
    province_state TEXT,
    lat NUMERIC,
    long NUMERIC,
    date DATE,
    confirmed_case INTEGER
);

COPY covid_cases FROM 'D:\COVID-19\global_confirmed_cases.csv' CSV HEADER;

CREATE TABLE covid_deaths (
    country_region TEXT,
    province_state TEXT,
    lat NUMERIC,
    long NUMERIC,
    date DATE,
    confirmed_deaths INTEGER
);

COPY covid_deaths FROM 'D:\COVID-19\global_confirmed_deaths.csv' CSV HEADER;

CREATE TABLE covid_time_series AS
SELECT 
c.country_region,
c.province_state,
c.lat,
c.long,
c.date,
c.confirmed_case ,
d.confirmed_deaths
FROM covid_cases c
LEFT JOIN covid_deaths d
ON c.country_region = d.country_region
AND c.province_state = d.province_state
AND c.date = d.date ;


SELECT date, 
SUM(confirmed_case) AS total_cases,
SUM(confirmed_deaths) AS total_deaths
FROM covid_time_series
GROUP BY date
ORDER BY date;


WITH daily_totals AS (
SELECT date,
SUM(confirmed_case) AS total_cases,
SUM(confirmed_deaths) AS total_deaths
FROM covid_time_series
GROUP BY date 
),
daily_diff AS(
SELECT date,
total_cases,
total_deaths,
total_cases - LAG(total_cases) OVER (ORDER BY date) AS new_cases,
total_deaths - LAG(total_deaths) OVER(ORDER BY date) AS new_deaths
FROM daily_totals
),
moving_avg AS(
SELECT date ,
new_cases,
new_deaths,
AVG (new_cases) OVER(ORDER BY date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS new_cases_7d_avg,
AVG (new_deaths) OVER(ORDER BY date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS new_deaths_7d_avg
FROM daily_diff
)
SELECT *FROM moving_avg WHERE date > '2020-01-28';


-- top 5 countries with highest total cases of latest date
SELECT country_region,
SUM(confirmed_case) AS total_cases
FROM covid_time_series
WHERE date = (SELECT MAX(date) FROM covid_time_series)
GROUP BY country_region
ORDER BY total_cases DESC
LIMIT 5;

--Growth rate per country for last 14 days
WITH country_latest AS(
SELECT country_region , date , SUM (confirmed_case) AS total_cases
FROM covid_time_series
GROUP BY country_region, date
),
cases_14_days_ago AS (
SELECT country_region, total_cases AS cases_14_days_ago
FROM country_latest
WHERE date = (SELECT MAX(date) - INTERVAL '14 days' FROM country_latest)
),
cases_latest AS(
SELECT country_region, total_cases AS latest_cases
FROM country_latest
WHERE date = (SELECT MAX(date) FROM country_latest)
)
SELECT
c.latest_cases,
c.country_region,
c.latest_cases - c14.cases_14_days_ago AS increase,
ROUND(
CASE WHEN c14.cases_14_days_ago > 0
THEN 100.0 * (c.latest_cases - c14.cases_14_days_ago) / c14.cases_14_days_ago
ELSE NULL
END, 2) AS growth_percent
FROM cases_latest c
JOIN cases_14_days_ago c14 ON c.country_region = c14.country_region
ORDER BY growth_percent DESC
LIMIT 10;


