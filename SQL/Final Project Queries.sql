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



--9) With the knowledge from the previous query , wich state has the highest proportion of customers for each seller. 


   WITH customers_by_state AS (
 SELECT customer_state ,COUNT(customer_id) AS customers_per_state
 FROM customers 
 GROUP BY customer_state),
 
  sellers_by_state AS (
 SELECT seller_state , COUNT(seller_id) AS sellers_per_state 
 FROM sellers 
 GROUP BY seller_state ) 


 SELECT COALESCE(cbs.customer_state,sbs.seller_state) AS state , COALESCE(cbs.customers_per_state, 0) AS customers , COALESCE(sbs.sellers_per_state, 0) AS sellers , 
 CASE 
 WHEN sbs.sellers_per_state IS NULL AND cbs.customers_per_state IS NOT NULL THEN cbs.customers_per_state   
 WHEN cbs.customers_per_state IS NULL THEN 0
 ELSE CAST(cbs.customerS_per_state *1.00 / sbs.sellers_per_state AS DECIMAL(10,2)) 
 END AS customers_Per_Seller, 

 CASE 
 WHEN cbs.customers_per_state IS NULL THEN 'No Customers'
 WHEN cbs.customers_per_state <5 THEN 'Very Low'
 WHEN cbs.customers_per_state <10 THEN 'Low'
 WHEN cbs.customers_per_state <50 THEN 'Medium'
WHEN cbs.customers_per_state <100 THEN 'High'
ELSE 'Very High'
END AS customer_qty_category
 FROM customers_by_state cbs 
 FULL OUTER JOIN sellers_by_state sbs ON cbs.customer_state = sbs.seller_state ; 











--10) Now that we have the states with the best customer to seller ratio , we wanna analyse the states with atleast a meedium customer_qty_ and a customers_per_sellers of 3 or more or with a high or very high customer qty
--we already know that overall the majority of sales come from the same state but , is it the case for this states , what are the best categories? etc .Lets go deeper and create a stored procedure that can be used 
--In the future to do this analysis with wichever states has a good customer amount and ratio. 

 DROP PROCEDURE IF EXISTS dbo.sales_analysis_per_state ;
GO
CREATE PROCEDURE dbo.sales_analysis_per_state 
@state NVARCHAR(10) 
AS 
BEGIN 
SELECT  COALESCE(c.customer_state,s.seller_state) AS state , COUNT(oi.order_item_id) AS amount_of_items_ordered , COUNT(DISTINCT oi.seller_id) AS amount_of_sellers , 
CAST( COUNT(DISTINCT oi.order_item_id) *1.00 / COUNT(DISTINCT oi.seller_id) AS DECIMAL(10,2)) AS customers_per_seller , pc.product_category_name_english , SUM(oi.price) AS sales_total ,
CAST(SUM(oi.price) *1.00 /  COUNT(DISTINCT oi.seller_id) AS DECIMAL(10,2)) AS sales_per_seller 
FROM sellers s 
INNER JOIN order_items oi ON oi.seller_id = s.seller_id 
INNER JOIN products p ON p.product_id = oi.product_id 
INNER JOIN orders o ON o.order_id = oi.order_id    
INNER JOIN product_category pc ON pc.product_category_id = p.product_category_id 
INNER JOIN customers c ON c.customer_id = o.customer_id
WHERE COALESCE(c.customer_state,s.seller_state) = @state
GROUP BY COALESCE(c.customer_state,s.seller_state),p.product_category_id ,pc.product_category_name_english
HAVING CAST(SUM(oi.price) *1.00 /  COUNT(DISTINCT oi.seller_id) AS DECIMAL(10,2)) > 250 AND COUNT(DISTINCT oi.seller_id) > 2
ORDER BY CAST(SUM(oi.price) *1.00 /  COUNT(DISTINCT oi.seller_id) AS DECIMAL(10,2)) DESC;
END;


EXEC dbo.sales_analysis_per_state @state = 'SP'       RJ  MG   DF   SP










-- CUSTOMERS SATISFACTION 
--11) Is any of this states and category combinations having a worse average review score than the others? 
--This could be a good opportunity for sellers to open stores in those states due to the softer competition.


SELECT  CONCAT(pc.product_category_name_english ,' in ', c.customer_state) AS category_state  , CAST(AVG(ore.review_score * 1.00) AS DECIMAL(10,2)) AS average_score
FROM customers c
INNER JOIN orders o ON c.customer_id = o.customer_id
INNER JOIN order_reviews ore ON o.order_id = ore.order_id
INNER JOIN order_items oi ON oi.order_id = o.order_id
INNER JOIN products p ON p.product_id = oi.product_id
INNER JOIN product_category pc ON pc.product_category_id = p.product_category_id
GROUP BY c.customer_state, pc.product_category_name_english
HAVING  CONCAT(pc.product_category_name_english ,' in ', c.customer_state) IN ('construction_tools_construction in SP','health_beauty in RJ','watches_gifts in SP')
ORDER BY average_score ASC;

--watches gifts and construction_tools_construction product categories in Sao Paulo have the overall lower satisfaction scores , meaning that this might be the best
--business opportunities for sellers to open stores in those states and categories due to the softer competition and the high demand from customers. 








--12)Does the shipping times affect the overall reviews of the customers? Is the shipment the number one priority to make the customers to change from the competition to our company?

WITH score_shipment AS(
SELECT SUM(freight_value) AS order_freight_value , o.order_estimated_delivery_date  , o.order_delivered_customer_date  , ore.review_score ,
CASE
WHEN  o.order_estimated_delivery_date > o.order_delivered_customer_date THEN 'late'
ELSE 'on_time'
END AS shipment_time_category  
FROM order_items oi 
INNER JOIN orders o ON o.order_id = oi.order_id 
INNER JOIN order_reviews ore ON ore.order_id = o.order_id
INNER JOIN customers c ON c.customer_id = o.customer_id 
INNER JOIN sellers s ON s.seller_id = oi.seller_id   
WHERE o.order_status = 'delivered' 
GROUP BY o.order_id ,  o.order_delivered_customer_date  , ore.review_score ,o.order_estimated_delivery_date) 
SELECT ss.shipment_time_category , CAST(AVG(ss.review_score * 1.00) AS DECIMAL(3,2)) AS avg_customer_rate 
FROM score_shipment ss 
GROUP BY ss.shipment_time_category;













