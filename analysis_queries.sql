use cab_booking;

-- Q1 - Find the top 10 riders by total fare spent (completed trips  only). 
SELECT 
    r.full_name passenger_name, SUM(fare_amount) total_spending
FROM
    trips t join riders r on t.rider_id = r.rider_id
WHERE
    status = 'Completed'
GROUP BY r.rider_id
order by 2 desc limit 10;

-- Q2 - Identify the top 10 drivers by  completed trips and total  earnings. 
SELECT 
    full_name,
    COUNT(*) completed_trips,
    SUM(t.fare_amount) total_earning
FROM
    trips t join drivers d ON t.driver_id = d.driver_id
WHERE
    t.status = 'Completed'
GROUP BY t.driver_id
ORDER BY COUNT(*) DESC , SUM(t.fare_amount) DESC limit 10;

-- Q3 - Find the top 5 cities by average  fare per completed trip. 
SELECT 
    city, ROUND(AVG(fare_amount), 2) avg_fare
FROM
    trips t
        JOIN
    zones z ON t.dropoff_zone_id = z.zone_id
WHERE
    t.status = 'completed'
GROUP BY city
ORDER BY AVG(fare_amount) DESC
LIMIT 5;

-- Q4 - Discover busy pickup zones (more than 50 trip requests)
SELECT 
    zone_name,
    city,
    COUNT(*) total_pickups
FROM
    trips  join zones on pickup_zone_id = zone_id
GROUP BY pickup_zone_id
HAVING COUNT(*) > 50;


-- Q5 - Find the average pickup wait time (request to pickup) by city and ride type. 
SELECT 
    city,
    ride_type,
    Round (AVG(TIMESTAMPDIFF(MINUTE,
        t.requested_at,
        t.pickup_at)),2) AS avg_wait_minutes
FROM
    trips t
        JOIN
    zones z ON t.pickup_zone_id = z.zone_id
WHERE
    t.status = 'Completed'
GROUP BY city , ride_type;


-- Q6 - Find riders who requested trips but never completed one. 
SELECT 
    r.rider_id, 
    r.full_name,
    r.city
FROM 
    riders r
WHERE 
    EXISTS (
        SELECT 1 
        FROM trips t 
        WHERE t.rider_id = r.rider_id
    )
    AND NOT EXISTS (
        SELECT 1 
        FROM trips t 
        WHERE t.rider_id = r.rider_id 
          AND t.status = 'Completed'
    );
    
-- Q7 - Measure surge impact: trips and average fare at each surge multiplier.
SELECT 
    surge_multiplier,
    COUNT(*) trips,
    ROUND(AVG(fare_amount), 2) avg_fare
FROM
    trips
WHERE
    status = 'completed'
GROUP BY surge_multiplier
ORDER BY 1;

-- Q8 - Find the busiest hours and days of the week for trip requests. 
SELECT 
    HOUR(requested_at) AS hour_of_day,
    COUNT(trip_id) AS total_trip_requests
FROM 
    trips
GROUP BY 
    HOUR(requested_at)
ORDER BY 
    total_trip_requests DESC;

SELECT 
    DAYNAME(requested_at) AS day_of_week,
    COUNT(trip_id) AS total_trip_requests
FROM 
    trips
GROUP BY 
    DAYNAME(requested_at)
ORDER BY 
    total_trip_requests DESC;
    
-- Q9 - Identify riders who have never requested a trip. 
SELECT 
    full_name
FROM
    riders r
        LEFT JOIN
    trips t ON r.rider_id = t.rider_id
GROUP BY full_name
HAVING COUNT(t.rider_id) = 0;

-- Q10 - Calculate the cancellation rate and no-driver rate by city, and the most common cancel reasons.
SELECT 
    z.city,
    COUNT(t.trip_id) AS total_requests,
    
    -- Percentage of Cancelled Trips
    ROUND(
        (SUM(CASE WHEN t.status = 'Cancelled' THEN 1 ELSE 0 END) * 100.0) / COUNT(t.trip_id), 
        2
    ) AS pct_cancelled,
    
    -- Percentage of No Driver Available Trips
    ROUND(
        (SUM(CASE WHEN t.status = 'No Driver Available' THEN 1 ELSE 0 END) * 100.0) / COUNT(t.trip_id), 
        2
    ) AS pct_no_driver_available,
    
    -- Combined Unfulfilled Rate
    ROUND(
        (SUM(CASE WHEN t.status IN ('Cancelled', 'No Driver Available') THEN 1 ELSE 0 END) * 100.0) / COUNT(t.trip_id), 
        2
    ) AS pct_total_unfulfilled

FROM 
    trips t
JOIN 
    zones z ON t.pickup_zone_id = z.zone_id
GROUP BY 
    z.city
ORDER BY 
    pct_total_unfulfilled DESC;
    
SELECT 
    cancel_reason,
    cancelled_by,
    COUNT(trip_id) AS total_cancellations
FROM 
    trips
WHERE 
    status = 'Cancelled'
GROUP BY 
    cancel_reason,
    cancelled_by
ORDER BY 
    total_cancellations DESC;

    
-- Bonus 1 - Calculate each driver's earnings per hour from completed trips (total fare / total trip hours).
SELECT 
    d.driver_id,
    d.full_name,
    d.city,
    COUNT(t.trip_id) AS total_completed_trips,
    ROUND(SUM(t.fare_amount), 2) AS total_earnings,
    ROUND(SUM(t.duration_min) / 60.0, 2) AS total_trip_hours,
    ROUND(
        SUM(t.fare_amount) / NULLIF(SUM(t.duration_min) / 60.0, 0), 
        2
    ) AS earnings_per_hour
FROM 
    drivers d
JOIN 
    trips t ON d.driver_id = t.driver_id
WHERE 
    t.status = 'Completed'
GROUP BY 
    d.driver_id,
    d.full_name,
    d.city
HAVING 
    total_trip_hours > 0
ORDER BY 
    earnings_per_hour DESC;
    
-- Bonus 2 - Compare average fare and wait time between peak hours (8-10 am and 5-8 pm) and non-peak hours.
SELECT 
    CASE 
        WHEN (HOUR(requested_at) BETWEEN 8 AND 9) OR (HOUR(requested_at) BETWEEN 17 AND 19) 
        THEN 'Peak Hours'
        ELSE 'Non-Peak Hours'
    END AS time_period,
    ROUND(AVG(fare_amount),2) AS avg_fare,
    ROUND(AVG(TIMESTAMPDIFF(MINUTE, requested_at, pickup_at)),2) AS avg_wait_time_min
FROM trips
WHERE status = 'Completed'
GROUP BY time_period;

-- Bonus 3 - Use a window function (RANK) to find the top driver in each city by total fare.
WITH DriverCityFares AS (
    SELECT 
        d.driver_id,
        d.full_name,
        d.city,
        SUM(t.fare_amount) AS total_fare
    FROM drivers d
    JOIN trips t ON d.driver_id = t.driver_id
    WHERE t.status = 'Completed'
    GROUP BY d.driver_id, d.full_name, d.city
),
RankedDrivers AS (
    SELECT 
        driver_id,
        full_name,
        city,
        total_fare,
        RANK() OVER (PARTITION BY city ORDER BY total_fare DESC) AS rnk
    FROM DriverCityFares
)
SELECT 
    city,
    full_name,
    total_fare
FROM RankedDrivers
WHERE rnk = 1 
ORDER BY total_fare DESC;
