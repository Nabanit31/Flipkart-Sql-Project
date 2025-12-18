create database  flipkart_logistics_db;

use flipkart_logistics_db;

show tables;

select * from agents;
select * from orders;
select * from routes;
select * from shipmenttracking;
select * from warehouses;

-- > Task 1: Data Cleaning & Preparation 
-- > Identify and delete duplicate Order_ID records
select order_id,count(*) as duplicate_count from orders
group by order_id
having count(*)>1; 

-- > AS we can see that there is no Duplicate Values.

-- > Replace null Traffic_Delay_Min with the average delay for that route.
select * from routes 
where traffic_delay_min is null;

-- > We can there is no null values in the traffic_delay_min
-- > Convert all date columns into YYYY-MM-DD format using SQL functions.
-- As  we can see the Datatime format is in the correct format so we dont need to change this. 

-- > Ensure that no Actual_Delivery_Date is before Order_Date (flag such records)

select * from orders;

select order_id,order_date,actual_delivery_date 
from orders 
where order_date > actual_delivery_date;

-- > we can see there is no actual_delivery_date before then order_date

-- > Task 2: Delivery Delay Analysis
-- > Calculate delivery delay (in days) for each order 

SELECT 
    order_id,
    warehouse_id,
    route_id,
    agent_id,
    order_date,
    actual_delivery_date,
    DATEDIFF(actual_delivery_date, order_date) AS Delivery_Delay_Days
FROM
    orders;

-- > As we can see the delay in delivery in days
-- > Find Top 10 delayed routes based on average delay days

SELECT 
    route_id,
    ROUND(AVG(DATEDIFF(actual_delivery_date, order_date)),
            2) AS Avg_Delivery_Delay_Days
FROM
    orders
GROUP BY route_id
ORDER BY Avg_Delivery_Delay_Days DESC
LIMIT 10;

-- >  as we can see RT_02 route_id has highest delivery days

-- > Use window functions to rank all orders by delay within each warehouse.

SELECT
    Warehouse_ID,
    Order_ID,
    DATEDIFF(Actual_Delivery_Date, Order_Date) AS Delay_Days,
    RANK() OVER (
        PARTITION BY Warehouse_ID
        ORDER BY DATEDIFF(Actual_Delivery_Date, Order_Date) DESC
    ) AS Delay_Rank
FROM orders;

-- > as we can see in Delay_rank 1 is warehouse_id WH_01 and order_id FLP-ORD-0055
-- > Task 3: Route Optimization Insights

select * from routes;
select * from orders;

SELECT 
    r.route_id,
    ROUND(AVG(DATEDIFF(o.actual_delivery_date, o.order_date)),
            2) AS delivery_time_delay,
    ROUND(AVG(r.traffic_delay_min), 2) AS Avg_Traffic_Delay_min,
    ROUND(SUM((r.distance_km) / (average_travel_time_min)),
            2) AS efficiency_ratio
FROM
    routes r
        JOIN
    orders o ON r.Route_id = o.Route_ID
GROUP BY r.route_id
ORDER BY efficiency_ratio DESC; 

-- > As we can see 'RT_19', delivery_time_delay : '4.07', Avg_traffic : '50.00', '112.22' is the highest

-- > Identify 3 routes with the worst efficiency ratio



SELECT 
    r.route_id,
    ROUND(SUM((r.distance_km) / (average_travel_time_min)),
            2) AS efficiency_ratio
FROM
    routes r
        JOIN
    orders o ON r.Route_id = o.Route_ID
GROUP BY r.route_id
ORDER BY efficiency_ratio ASC
LIMIT 3; 
 
-- > Find routes with >20% delayed shipments.
SELECT 
    Route_ID,
    ROUND((SUM(CASE
                WHEN Actual_Delivery_Date > Expected_Delivery_Date THEN 1
                ELSE 0
            END) / COUNT(*)) * 100,
            2) AS Delayed_Percent
FROM
    orders
GROUP BY Route_ID
HAVING Delayed_Percent > 20
ORDER BY delayed_percent DESC;

-- > as we can see the te highest Delayed percent is 54.55 on route_id

-- > Recommend potential routes for optimization.

select * from orders;
select * from routes;
SELECT 
    o.Route_ID,
    ROUND(AVG(DATEDIFF(o.Actual_Delivery_Date, o.Order_Date)),
            2) AS Avg_Delivery_Days,
    ROUND(AVG(r.Traffic_Delay_Min), 2) AS Avg_Traffic_Delay_Min,
    ROUND(SUM(r.Distance_KM) / AVG(r.Traffic_Delay_Min),
            2) AS Efficiency_Ratio,
    ROUND((SUM(CASE
                WHEN o.Actual_Delivery_Date > o.Expected_Delivery_Date THEN 1
                ELSE 0
            END) / COUNT(*)) * 100,
            2) AS Delayed_Percent
FROM
    orders o
        JOIN
    routes r ON o.Route_ID = r.Route_ID
GROUP BY o.Route_ID;


-- Task 4: Warehouse Performance 
-- ● Find the top 3 warehouses with the highest average processing time.

select * from orders;
select * from warehouses;

SELECT 
    warehouse_id, average_processing_time_min
FROM
    warehouses
ORDER BY average_processing_time_min DESC
LIMIT 3;
-- Here we can see # warehouse_id, average_processing_time_min
-- 'WH_10', '117' is the Highest time taking

-- > Calculate total vs. delayed shipments for each warehouse.


SELECT 
    warehouse_id,
    COUNT(*) AS total_shipmemts,
    SUM(CASE
        WHEN actual_delivery_date > Expected_delivery_date THEN 1
        ELSE 0
    END) AS Delayed_Shipment,
    COUNT(*) - SUM(CASE
        WHEN actual_delivery_date > Expected_delivery_date THEN 1
        ELSE 0
    END) AS onTime_shipments
FROM
    orders
GROUP BY warehouse_id;
 

-- > Use CTEs to find bottleneck warehouses where processing time > global average.

with AvgTime as (
select avg(average_processing_time_min) as global_avg_time
from warehouses
)
SELECT 
    w.warehouse_id,
    w.warehouse_name,
    w.city,
    w.average_processing_time_min
FROM
    warehouses w,
    AvgTime
WHERE
    w.average_processing_time_min > AvgTime.global_avg_time
ORDER BY w.average_processing_time_min DESC;

-- > Rank warehouses based on on-time delivery percentage.

select warehouse_id,
round(sum(case when actual_delivery_date <= expected_delivery_date then 1 else 0 end)/count(*)* 100
,2) as onTime_percent,
RANK() OVER (
        ORDER BY 
            (SUM(CASE WHEN Actual_Delivery_Date <= Expected_Delivery_Date THEN 1 ELSE 0 END) / COUNT(*)) DESC
    ) AS Warehouse_Rank
from orders
group by warehouse_id
order by onTime_percent desc; 

-- > Task 5: Delivery Agent Performance
-- > Rank agents (per route) by on-time delivery percentage

select * from routes;
show tables;
select * from orders;
select * from agents;

SELECT 
    a.Agent_ID,
    a.Agent_Name,
    a.Route_ID,
    ROUND(
        (SUM(CASE WHEN o.Actual_Delivery_Date <= o.Expected_Delivery_Date THEN 1 ELSE 0 END) / COUNT(*)) * 100, 
        2
    ) AS OnTime_Percent,
    RANK() OVER (
        PARTITION BY a.Route_ID
        ORDER BY 
            (SUM(CASE WHEN o.Actual_Delivery_Date <= o.Expected_Delivery_Date THEN 1 ELSE 0 END) / COUNT(*)) DESC
    ) AS Route_Rank
FROM agents a
JOIN orders o ON a.Agent_ID = o.Agent_ID
GROUP BY a.Agent_ID, a.Agent_Name, a.Route_ID
ORDER BY a.Route_ID, Route_Rank;

-- > Find agents with on-time % < 80%.

select Agent_id,agent_name,on_time_delivery_percentage
from agents
where on_time_delivery_percentage < 80
order by on_time_delivery_percentage desc;

 -- we can see Pooja Nair has the closest on-time delivery Percentage.
 
-- Compare average speed of top 5 vs bottom 5 agents using subqueries

select * from agents;

			
       SELECT 
    (SELECT 
            ROUND(AVG(Avg_Speed_KMPH), 2)
        FROM
            agents
        ORDER BY On_Time_Delivery_Percentage DESC
        LIMIT 5) AS Top5_Avg_Speed,
    (SELECT 
            ROUND(AVG(Avg_Speed_KMPH), 2)
        FROM
            agents
        ORDER BY On_Time_Delivery_Percentage ASC
        LIMIT 5) AS Bottom5_Avg_Speed;
        
-- Suggestion: Training & Workload Balancing for Low Performers
-- Based on analysis, agents with on-time delivery % < 80% need route optimization 
-- and time management training. Overloaded agents should have deliveries reassigned 
-- or rotated to balance workload and reduce delays. Mentorship from top agents 
-- and performance tracking can further improve efficiency.

        
-- Task 6: Shipment Tracking Analytics
-- For each order, list the last checkpoint and time.

show tables;
select * from routes;


select * from shipmenttracking;

SELECT 
    order_id, checkpoint AS Last_checkpoint, checkpoint_time
FROM
    shipmenttracking
    order by order_id;
    
SELECT 
    order_id,
    SUBSTRING_INDEX(
        GROUP_CONCAT(checkpoint ORDER BY checkpoint_time DESC), ',', 1
    ) AS Last_Checkpoint,
    MAX(checkpoint_time) AS Last_Checkpoint_Time
FROM shipmenttracking
GROUP BY order_id;
    
    
-- Find the most common delay reasons (excluding None).

SELECT 
    Delay_Reason, COUNT(*) AS Total_Count
FROM
    shipmenttracking
WHERE
    delay_reason <> 'None'
GROUP BY delay_reason
ORDER BY total_count DESC; 

-- Identify orders with >2 delayed checkpoints

SELECT 
    Order_ID,
    COUNT(*) AS Delayed_Checkpoints
FROM shipmenttracking
WHERE Delay_Minutes > 0
GROUP BY Order_ID
HAVING COUNT(*) > 2
ORDER BY Delayed_Checkpoints DESC;




show tables;

select * from orders;

-- Average Delivery Delay per Region (Start_Location)

SELECT 
    r.start_location AS Region,
    ROUND(AVG(DATEDIFF(o.actual_delivery_date,
                    o.expected_delivery_date)),
            2) AS Avg_Delivery_Delay_Days
FROM
    orders o
        JOIN
    routes r ON o.route_id = r.route_id
GROUP BY r.start_location
ORDER BY avg_delivery_delay_days DESC;

-- On-Time Delivery % = (Total On-Time Deliveries / Total Deliveries) * 100

SELECT 
    *
FROM
    routes;

SELECT 
    ROUND(
        (SUM(CASE WHEN Actual_Delivery_Date <= Expected_Delivery_Date THEN 1 ELSE 0 END) / COUNT(*)) * 100, 
        2
    ) AS OnTime_Delivery_Percentage
FROM orders;

-- Average Traffic Delay per Route

select * from routes;

SELECT 
    Route_id,
    start_location,
    end_location,
    ROUND(AVG(traffic_delay_min), 2) AS Traffic_delay_per_Route
FROM
    Routes
GROUP BY route_id , start_location , end_location
order by Traffic_delay_per_Route Desc; 
