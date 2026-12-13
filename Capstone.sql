CREATE TABLE customers
	(customer_id	INT PRIMARY KEY,
	customer_name	VARCHAR(100) NOT NULL,
	region			VARCHAR(50),
	segment			VARCHAR(50),
	signup_date		DATE);

CREATE TABLE products
	(product_id		INT PRIMARY KEY,
	product_name	VARCHAR(50) NOT NULL,
	category		VARCHAR(50),
	unit_price		DECIMAL(12,2));

CREATE TABLE orders
	(order_id		BIGINT PRIMARY KEY,
	order_date		DATE NOT NULL,
	customer_id		INT NOT NULL,
	product_id		INT NOT NULL,
	quantity		INT,
	unit_price		DECIMAL(12,2),
	discount_rate	DECIMAL(5,2),
	total_amount	DECIMAL(14,2),
	order_status	VARCHAR(50),
	sales_channel	VARCHAR(50),
	
	CONSTRAINT 		fk_orders_customers
		FOREIGN KEY (customer_id)
		REFERENCES 	customers(customer_id),
	
	CONSTRAINT 		fk_orders_products
		FOREIGN KEY (product_id)
		REFERENCES 	products(product_id));

SELECT *
FROM CUSTOMERS
LIMIT 5

--QUESTION 1 - FILTERING + AGGREGATION
SELECT	--region, sales_channel,
		COUNT(order_id) AS total_qualifying_orders,
		SUM(total_amount) AS total_sales_amount
FROM orders o
	JOIN customers c
	ON o.customer_id = c.customer_id
WHERE region IN ('Abuja', 'Lagos')
	AND sales_channel IN ('Web', 'Mobile')
	AND order_status = 'Completed'
	AND order_date BETWEEN '2026-01-01' AND '2026-06-30'
--GROUP BY region, sales_channel
--ORDER BY total_sales_amount DESC;

--QUESTION 2 - JOIN + GROUP BY + HAVING + CASE
SELECT c.customer_id, customer_name,
		COUNT(order_id) AS number_of_completed_orders,
		SUM(total_amount) AS total_completed_spending,
		CASE
			WHEN SUM(total_amount) > 1500000 THEN 'High Value'
			WHEN SUM(total_amount) >= 500000 THEN 'Medium Value'
			ELSE 'Low Value'
		END AS customer_classification
FROM orders o
	JOIN customers c
	ON o.customer_id = c.customer_id
WHERE order_status = 'Completed'
GROUP BY c.customer_id, customer_name
HAVING COUNT(order_id) >= 5
	   AND SUM(total_amount) > 1500000
ORDER BY total_completed_spending DESC;

--QUESTION 3 - CTE / SUBQUERY + AGGREGATION
SELECT category, average_order_value
FROM 
	(SELECT category, ROUND(AVG(total_amount),2) AS average_order_value
	 FROM orders o
	 JOIN products p
	 	ON o.product_id = p.product_id
	 WHERE order_status = 'Completed'
	 GROUP BY category) 
ORDER BY average_order_value DESC
LIMIT 1;
---------------------
WITH category_average AS
	(SELECT category, ROUND(AVG(total_amount), 2) AS average_order_value
	 FROM orders o
	 	  JOIN products p
		  ON o.product_id = p.product_id
	 WHERE order_status = 'Completed'
	 GROUP BY category)
SELECT category, average_order_value
FROM category_average
WHERE average_order_value =
		(SELECT MAX(average_order_value)
		 FROM category_average);

--QUESTION 4 - WINDOW FUNCTIONS
WITH regional_ranking AS
	(SELECT 	region, SUM(total_amount) AS total_sales,
				DENSE_RANK()
				OVER(ORDER BY SUM(total_amount) DESC) AS region_rank
	FROM 		orders o
		JOIN 	customers c
		ON 		o.customer_id = c.customer_id
	WHERE 		order_status = 'Completed'
	GROUP BY 	region)

SELECT 	region, total_sales, region_rank
FROM 	regional_ranking
WHERE 	region_rank = 2;

--QUESTION 5 - VIEW + INDEX + CRUD + FUNCTION
CREATE OR REPLACE VIEW vw_completed_sales AS
SELECT
	order_id, order_date, customer_name, region, segment,
	product_name, category, quantity, total_amount, sales_channel
FROM
	orders o
	JOIN products p
		ON o.product_id = p.product_id
	JOIN customers c
		ON o.customer_id = c.customer_id
WHERE order_status = 'Completed';

--1. Query the view and identify the product with the HIGHEST total completed sales.
SELECT *
FROM vw_completed_sales;

SELECT 		product_name,
			ROUND(SUM(total_amount), 2) AS total_sales
FROM 		vw_completed_sales
GROUP BY 	product_name
ORDER BY 	total_sales DESC
LIMIT 		1;

--2. Create an index on orders.customer_id using the exact name: idx_orders_customer_id
CREATE INDEX IF NOT EXISTS idx_orders_customer_id
ON orders(customer_id);

/* 3. Demonstrate an UPDATE operation and then ROLLBACK or reverse the change
   so that the original project dataset remains unchanged.*/
BEGIN;
UPDATE 	orders
SET 	order_status = 'Pending'
WHERE 	order_id = 500001;

SELECT 	order_id, order_status
FROM 	orders
WHERE 	order_id = 500001

ROLLBACK;

--4. Create a PostgreSQL function using the exact name: fn_customer_order_summary
CREATE FUNCTION fn_customer_order_summary(p_customer_id INT)
RETURNS TABLE(
	customer_id INT, customer_name VARCHAR(100), region VARCHAR(50), segment VARCHAR(50),
	total_orders INT, completed_orders INT, total_completed_sales DECIMAL(14,2))
LANGUAGE sql
AS $$
SELECT c.customer_id, customer_name, region, segment,
		COUNT(order_id) AS total_orders,
		COUNT(CASE
					WHEN order_status = 'Completed' THEN 1
					END) AS completed_orders,
		COALESCE(ROUND(SUM(CASE
								WHEN order_status = 'Completed' THEN total_amount
								ELSE 0
								END), 2), 0) AS total_completed_sales
FROM customers c
	LEFT JOIN orders o
	ON c.customer_id = o.customer_id
WHERE c.customer_id = p_customer_id
GROUP BY c.customer_id, customer_name, region, segment
$$

SELECT *
FROM fn_customer_order_summary(1001);