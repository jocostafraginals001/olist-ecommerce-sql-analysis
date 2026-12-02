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








