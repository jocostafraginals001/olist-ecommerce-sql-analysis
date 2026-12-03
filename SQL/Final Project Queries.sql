--1)We first analyse the overall orders from different categories to see what model of business are the most profitable. 




SELECT c.product_category_name_english AS Product_Category , 
COUNT(oi.order_item_id) AS CategoryOrders , 
CAST(COUNT(oi.order_item_id) * 100.00 / SUM(COUNT(oi.order_item_id )) OVER()  AS DECIMAL(10,2)) AS CategoryOrdersPercentageFromTotal,
SUM(oi.price) AS TotalCategoryPriceValue, 
CAST(SUM (oi.price) * 100.00 / SUM(SUM(oi.price)) OVER() AS DECIMAL(10,2)) AS TotalPriceValuePercentageFromTotal

FROM product_category c 
INNER JOIN products p ON c.product_category_id = p.product_category_id 
INNER JOIN order_items oi ON p.product_id = oi.product_id
GROUP BY c.product_category_name_english 
ORDER BY (CAST(COUNT(oi.order_item_id) * 100.00 / SUM(COUNT(oi.order_item_id )) OVER()  AS DECIMAL(10,2)) + CAST(SUM (oi.price) * 100.00 / SUM(SUM(oi.price)) OVER() AS DECIMAL(10,2))) /2 DESC;






--2) Is it important to accept all types of payments or mayority of users just use one type 

SELECT CASE 
WHEN payment_type = 'boleto' THEN 'boleto' 
WHEN payment_type = 'voucher' THEN 'voucher' 
ELSE 'card'
END AS payment_category , COUNT(order_payment_id) AS total_payments, CAST(COUNT(order_payment_id) *100.00 / SUM(COUNT(order_payment_id)) OVER() AS DECIMAL(5,2)) AS percentage_from_total_payments
FROM order_payments
WHERE payment_type != 'not_defined'
GROUP BY CASE WHEN payment_type = 'boleto' THEN 'boleto' 
WHEN payment_type = 'voucher' THEN 'voucher' 
ELSE 'card' END;

-- More than 80 percent of the payments are made via card , so accepting multiple payment methods might be better but not the first priority 






-- 3)Day hours with the most activity in terms of orders placed. 

SELECT DATEPART(HOUR, order_purchase_timestamp) AS Hour_of_the_day , COUNT(order_id) AS total_orders
FROM orders 
GROUP BY DATEPART(HOUR, order_purchase_timestamp)
ORDER BY DATEPART(HOUR, order_purchase_timestamp) ASC;





--4) Best 8 hour shift and best 16 hour shift in terms of orders placed.
DROP VIEW IF EXISTS HourlyOrders;

CREATE VIEW HourlyOrders AS
SELECT DATEPART(HOUR, order_purchase_timestamp) AS DayHour , COUNT(order_id) AS total_orders , ROW_NUMBER() OVER (ORDER BY DATEPART(HOUR, order_purchase_timestamp)) AS RowNum 
FROM orders 
GROUP BY DATEPART(HOUR, order_purchase_timestamp);


--Im creating a view to duplicate it and run the same query but with 24 more rows to be able to calculate the sum of the next 7 and 15 rows for all of them.

WITH DuplicateHours AS (
select DayHour, total_orders, RowNum 
FROM HourlyOrders 

UNION ALL 

select DayHour, total_orders, RowNum + 24 RowNum
FROM HourlyOrders 

), ShiftOrders AS(
 SELECT DayHour, total_orders , RowNum
 FROM DuplicateHours)
  
  
  
   SELECT TOP (24)  DayHour, Total_orders , SUM(total_orders) OVER ( ORDER BY RowNum ROWS BETWEEN  CURRENT ROW AND  7 FOLLOWING) AS CompleteShiftStartingFrom , 
   SUM(total_orders) OVER ( ORDER BY RowNum ROWS BETWEEN CURRENT ROW AND 15 FOLLOWING  ) AS CompleteTwoShiftsStartingFrom 
   FROM ShiftOrders 
   ORDER BY RowNum; 

--with this information we can conclude that theres definitely a pattern in the activity .The best 8 hour shift to be avaible for
-- customer service and processing of the ordersis from 10 am to 6 pm and the best 16 hour shift is from 8 am to 12  am.










--5) Is the freight cost a driven factor for the customers to place orders ? We can check if freight value or weight average from the categories is having an impact on the amount of orders placed. 
SELECT pc.product_category_name_english AS product_category , AVG(oi.freight_value) avg_freight_value , COUNT(order_item_id) AS order_amount
FROM  products p
INNER JOIN order_items oi ON oi.product_id = p.product_id
INNER JOIN product_category pc ON pc.product_category_id = p.product_category_id 
GROUP BY p.product_category_id, pc.product_category_name_english
ORDER BY AVG(oi.freight_value) ASC;

--Judging by the results , the freight value is not a factor for the customers to place orders.







--6) Is the delivery time on the other hand a factor for the customers to place orders? We can check if the delivery time is having an impact on the amount of orders placed. 

WITH delivery_times AS (
SELECT order_id , order_purchase_timestamp , order_delivered_customer_date , DATEDIFF(DAY, order_purchase_timestamp, order_delivered_customer_date) AS days_to_deliver , CASE 
WHEN DATEDIFF(DAY, order_purchase_timestamp, order_delivered_customer_date) < 5 THEN 'fast'
WHEN DATEDIFF(DAY, order_purchase_timestamp, order_delivered_customer_date) < 10 THEN 'medium'
ELSE 'slow'
END AS delivery_speed_category

FROM orders o 
WHERE o.order_status = 'delivered' ) SELECT delivery_speed_category , COUNT(order_id) AS total_orders , CAST(COUNT(order_id) * 100.00 / SUM(COUNT(order_id)) OVER() AS DECIMAL(5,2)) AS percentage_from_total_orders
FROM delivery_times 
GROUP BY delivery_speed_category
ORDER BY delivery_speed_category ASC; 

--)Vast majority of the orders are placed in the fast or medium delivery speed category , so having a slow delivery speed might be a factor for the customers to place orders.








--7)Is there a direct relationshio between this delivery times and the factor of the orders being placed from same or different states as the sellers?
DROP VIEW IF EXISTS orders_customers_sellers;
GO
CREATE VIEW orders_customers_sellers AS 
SELECT c.customer_id , c.customer_state , o.order_id , o.order_purchase_timestamp , o.order_deLivered_customer_date , oi.order_item_id , s.seller_id , s.seller_state 
FROM customers c 
INNER JOIN orders o ON o.customer_id = c.customer_id
INNER JOIN order_items oi ON oi.order_id = o.order_id
INNER JOIN sellers s ON s.seller_id = oi.seller_id
WHERE o.order_status = 'delivered';


WITH customer_seller_state_ship_time AS (
SELECT order_item_id , customer_state , seller_state ,
CASE 
WHEN customer_state = seller_state THEN 'same_state'
ELSE 'different_state'
END AS order_state_category , 
CASE 
WHEN DATEDIFF(DAY, order_purchase_timestamp, order_delivered_customer_date) < 5 THEN 'fast'
WHEN DATEDIFF(DAY, order_purchase_timestamp, order_delivered_customer_date) < 10 THEN 'medium'
ELSE 'slow'
END AS delivery_speed_category 
FROM orders_customers_sellers)
SELECT order_state_category , delivery_speed_category , CAST(COUNT(order_item_id) * 100.00 / SUM(COUNT(order_item_id)) OVER(PARTITION BY delivery_speed_category) AS DECIMAL(5,2)) AS percentage_from_speed_category_total
FROM customer_seller_state_ship_time
GROUP BY order_state_category , delivery_speed_category
ORDER BY delivery_speed_category ASC ,order_state_category ASC  ;







--8)Theres a direcct relationship that is more noticeable in the fast and slow categories while medium stays more balanced, does this means that sellers are  more likely 
--to receive orders from customers that live in the same state as their store is placed?


WITH customer_seller_state AS (
SELECT order_item_id , customer_state , seller_state ,
CASE 
WHEN customer_state = seller_state THEN 'same_state'
ELSE 'different_state'
END AS order_state_category
FROM orders_customers_sellers) 
SELECT order_state_category , COUNT(order_item_id) AS order_amount , CAST(COUNT(order_item_id) * 100.00 / SUM(COUNT(order_item_id)) OVER() AS DECIMAL(5,2)) AS percentage_from_total_orders 
FROM customer_seller_state 
GROUP BY order_state_category;
 --Majority of orders are placed from the same state as the seller, with this information , the location is also important to consider when deciding where to place a store.













