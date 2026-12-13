# Sunrise Supermarket – SQL Assignment 1

| | |
|---|---|
| **Name** | [Your Full Name] |
| **Student ID** | [Your Student ID] |
| **Repository** | `assignment_1_your_name-your_id` |
| **DBMS used** | Oracle SQL (Oracle Database / SQL Developer) |
| **SQL script** | [`sunrise_supermarket_v2.sql`](sunrise_supermarket_v2.sql) |

---

## 1. Summary of What I Did

I designed and built a small relational database for **Sunrise Supermarket**, populated it with sample data, and wrote SQL queries that answer management's questions about customers, products and sales trends. The script contains:

1. **Table creation** – four related tables with primary and foreign keys.
2. **Data population** – 5 shoppers, 8 goods in 4 categories, 15 sales and 25 sale details spread across August 2026.
3. **JOIN queries (3)** – `INNER JOIN` and `LEFT JOIN`.
4. **CTE query (1)** – shoppers who spend more than the average shopper.
5. **Window-function queries (4)** – `RANK()`, `ROW_NUMBER()`, a running total with `SUM() OVER`, and `LAG()`.

---

## 2. Business Scenario

Sunrise Supermarket sells products to customers, who place orders containing one or more items. Management wants to understand:

- **Who their customers are** (name, city, how often they shop),
- **What they buy** (products, categories, prices and quantities), and
- **How sales are trending over time** (revenue per sale, cumulative revenue, and shopping frequency).

### Naming used in the database

The assignment brief talks about customers, products, orders and order items. My tables use these equivalent names:

| Brief | My table | Purpose |
|---|---|---|
| Customers | `shoppers` | People who buy from the supermarket |
| Products | `goods` | Items for sale, with category and price |
| Orders | `sales` | One row per purchase (who and when) |
| Order items | `sale_details` | The goods and quantity inside each sale |

### Schema

```
shoppers (shopper_id PK, full_name, contact_email, home_city)
goods (good_id PK, good_name, good_category, unit_cost)
sales (sale_id PK, shopper_id FK → shoppers, sale_date)
sale_details (sale_detail_id PK, sale_id FK → sales, good_id FK → goods, units)
```

Relationships: one shopper has many sales; one sale has many sale details; one good appears in many sale details.

### Sample data at a glance

| Table | Rows | Notes |
|---|---|---|
| `shoppers` | 5 | Cities: Kigali, Huye, Musanze, Rubavu |
| `goods` | 8 | Categories: Food, Dairy, Drinks, Cleaning, Personal Care |
| `sales` | 15 | Dates from 2026-08-01 to 2026-08-30 |
| `sale_details` | 25 | 1–2 goods per sale |

---

## 3. How to Run

1. Open **Oracle SQL Developer** (or SQL*Plus / Oracle Live SQL) and connect to your database.
2. Open `sunrise_supermarket_v2.sql`.
3. Run the whole script (in SQL Developer press **F5 – Run Script**). It will create the tables, insert the data, `COMMIT`, and then run all the queries.
4. Check the output in the **Script Output** / **Query Result** tabs and compare with the expected results below.

> **Re-running the script:** the tables already exist after the first run. Drop them first, in this order because of the foreign keys:
>
> ```sql
> DROP TABLE sale_details;
> DROP TABLE sales;
> DROP TABLE goods;
> DROP TABLE shoppers;
> ```

> **Date display:** Oracle may display dates as `01-AUG-26` depending on your `NLS_DATE_FORMAT`. The results below show them as `YYYY-MM-DD` for readability.

---

## 4. Queries, Explanations and Results

Screenshots of each result from Oracle SQL Developer can be added to a `screenshots/` folder in this repository. The expected result tables below are what the queries return with the supplied data.

---

### 4.1 JOIN Queries

#### Query 3.1 – Every sale with shopper name, city and date (INNER JOIN)

```sql
SELECT
    s.sale_id,
    sh.full_name,
    sh.home_city,
    s.sale_date
FROM sales s
INNER JOIN shoppers sh
    ON s.shopper_id = sh.shopper_id
ORDER BY s.sale_id;
```

**Explanation:** `sales` only stores a `shopper_id`. The `INNER JOIN` on `shopper_id` swaps that number for the shopper's name and city. Only sales that have a matching shopper are returned; because of the foreign key, that is every sale.

**Expected result (15 rows):**

| SALE_ID | FULL_NAME | HOME_CITY | SALE_DATE |
|---|---|---|---|
| 1 | Claude Jean | Kigali | 2026-08-01 |
| 2 | Uwase Alice | Huye | 2026-08-02 |
| 3 | Niyonzima Eric | Kigali | 2026-08-03 |
| 4 | Mukamana Diane | Musanze | 2026-08-05 |
| 5 | Habimana Patrick | Rubavu | 2026-08-06 |
| 6 | Claude Jean | Kigali | 2026-08-08 |
| 7 | Niyonzima Eric | Kigali | 2026-08-10 |
| 8 | Uwase Alice | Huye | 2026-08-12 |
| 9 | Habimana Patrick | Rubavu | 2026-08-15 |
| 10 | Mukamana Diane | Musanze | 2026-08-17 |
| 11 | Claude Jean | Kigali | 2026-08-20 |
| 12 | Uwase Alice | Huye | 2026-08-22 |
| 13 | Niyonzima Eric | Kigali | 2026-08-25 |
| 14 | Habimana Patrick | Rubavu | 2026-08-27 |
| 15 | Mukamana Diane | Musanze | 2026-08-30 |

**Business interpretation:** Management can see exactly who bought on which day and from which city. Each of the five shoppers made three purchases, and Kigali (Claude Jean and Niyonzima Eric) accounts for 6 of the 15 sales.

---

#### Query 3.2 – Every sale detail with good name, category, cost and units

```sql
SELECT
    sd.sale_detail_id,
    g.good_name,
    g.good_category,
    g.unit_cost,
    sd.units
FROM sale_details sd
INNER JOIN goods g
    ON sd.good_id = g.good_id
ORDER BY sd.sale_detail_id;
```

**Explanation:** `sale_details` stores only a `good_id`. Joining to `goods` adds the product name, category and price to every line, showing what was actually sold and how many units.

**Expected result (25 rows):**

| SALE_DETAIL_ID | GOOD_NAME | GOOD_CATEGORY | UNIT_COST | UNITS |
|---|---|---|---|---|
| 1 | Rice Bag 5kg | Food | 6500 | 2 |
| 2 | Whole Milk 1L | Dairy | 1500 | 1 |
| 3 | Loaf of Bread | Food | 1200 | 3 |
| 4 | Orange Juice Bottle | Drinks | 2500 | 2 |
| 5 | Plain Yogurt | Dairy | 1000 | 2 |
| 6 | Soda Can 500ml | Drinks | 1000 | 4 |
| 7 | Laundry Bar Soap | Cleaning | 1800 | 2 |
| 8 | Toothpaste Tube | Personal Care | 2200 | 1 |
| 9 | Rice Bag 5kg | Food | 6500 | 1 |
| 10 | Orange Juice Bottle | Drinks | 2500 | 2 |
| 11 | Whole Milk 1L | Dairy | 1500 | 3 |
| 12 | Soda Can 500ml | Drinks | 1000 | 2 |
| 13 | Loaf of Bread | Food | 1200 | 2 |
| 14 | Laundry Bar Soap | Cleaning | 1800 | 1 |
| 15 | Plain Yogurt | Dairy | 1000 | 3 |
| 16 | Orange Juice Bottle | Drinks | 2500 | 1 |
| 17 | Toothpaste Tube | Personal Care | 2200 | 2 |
| 18 | Soda Can 500ml | Drinks | 1000 | 3 |
| 19 | Rice Bag 5kg | Food | 6500 | 2 |
| 20 | Whole Milk 1L | Dairy | 1500 | 2 |
| 21 | Orange Juice Bottle | Drinks | 2500 | 3 |
| 22 | Laundry Bar Soap | Cleaning | 1800 | 2 |
| 23 | Rice Bag 5kg | Food | 6500 | 1 |
| 24 | Plain Yogurt | Dairy | 1000 | 2 |
| 25 | Toothpaste Tube | Personal Care | 2200 | 3 |

**Business interpretation:** This is the "what do they buy" view. Rice, orange juice and milk appear repeatedly, so they are staple items to keep well stocked. Rice is the highest-priced item, so even small quantities move revenue.

---

#### Query 3.3 – All shoppers and their sales, including shoppers with no sales (LEFT JOIN)

```sql
SELECT
    sh.shopper_id,
    sh.full_name,
    sh.home_city,
    s.sale_id,
    s.sale_date
FROM shoppers sh
LEFT JOIN sales s
    ON sh.shopper_id = s.shopper_id
ORDER BY sh.shopper_id, s.sale_date;
```

**Explanation:** A `LEFT JOIN` keeps **every** row from `shoppers` (the left table). If a shopper has no matching sale, `sale_id` and `sale_date` come back as `NULL` instead of the shopper disappearing. This is how management would find registered shoppers who have never bought anything.

**Expected result (15 rows):**

| SHOPPER_ID | FULL_NAME | HOME_CITY | SALE_ID | SALE_DATE |
|---|---|---|---|---|
| 1 | Claude Jean | Kigali | 1 | 2026-08-01 |
| 1 | Claude Jean | Kigali | 6 | 2026-08-08 |
| 1 | Claude Jean | Kigali | 11 | 2026-08-20 |
| 2 | Uwase Alice | Huye | 2 | 2026-08-02 |
| 2 | Uwase Alice | Huye | 8 | 2026-08-12 |
| 2 | Uwase Alice | Huye | 12 | 2026-08-22 |
| 3 | Niyonzima Eric | Kigali | 3 | 2026-08-03 |
| 3 | Niyonzima Eric | Kigali | 7 | 2026-08-10 |
| 3 | Niyonzima Eric | Kigali | 13 | 2026-08-25 |
| 4 | Mukamana Diane | Musanze | 4 | 2026-08-05 |
| 4 | Mukamana Diane | Musanze | 10 | 2026-08-17 |
| 4 | Mukamana Diane | Musanze | 15 | 2026-08-30 |
| 5 | Habimana Patrick | Rubavu | 5 | 2026-08-06 |
| 5 | Habimana Patrick | Rubavu | 9 | 2026-08-15 |
| 5 | Habimana Patrick | Rubavu | 14 | 2026-08-27 |

**Business interpretation:** No `NULL` rows appear, so every registered shopper has purchased at least once and each has returned twice more. In a larger dataset, `NULL` rows here would identify inactive customers for a re-engagement campaign.

---

### 4.2 CTE Query

#### Query 4.1 – Shoppers whose total spend is above the average total spend

```sql
WITH shopper_totals AS (
    SELECT
        sh.shopper_id,
        sh.full_name,
        SUM(sd.units * g.unit_cost) AS total_spend
    FROM shoppers sh
    JOIN sales s
        ON sh.shopper_id = s.shopper_id
    JOIN sale_details sd
        ON s.sale_id = sd.sale_id
    JOIN goods g
        ON sd.good_id = g.good_id
    GROUP BY
        sh.shopper_id,
        sh.full_name
)
SELECT
    shopper_id,
    full_name,
    total_spend
FROM shopper_totals
WHERE total_spend > (
    SELECT AVG(total_spend)
    FROM shopper_totals
)
ORDER BY total_spend DESC;
```

**Explanation:**
1. The CTE `shopper_totals` joins all four tables and calculates each shopper's total spend as `units × unit_cost` summed over all their purchases.
2. The main query reuses the CTE twice: once for the rows and once, in the subquery, to calculate the average of all totals.
3. Only shoppers above that average are kept.

Totals per shopper: Claude Jean 28,500; Uwase Alice 17,700; Niyonzima Eric 16,700; Mukamana Diane 28,400; Habimana Patrick 20,900. The average is **22,440**.

**Expected result (2 rows):**

| SHOPPER_ID | FULL_NAME | TOTAL_SPEND |
|---|---|---|
| 1 | Claude Jean | 28500 |
| 4 | Mukamana Diane | 28400 |

**Business interpretation:** Two of the five shoppers, Claude Jean and Mukamana Diane, are the high-value customers. Together they spend 56,900 out of 112,200 total (about 50.7% of revenue), so they are natural candidates for loyalty rewards.

---

### 4.3 Window Function Queries

#### Query 5.1 – Rank shoppers by total amount spent (`RANK`)

```sql
SELECT
    sh.shopper_id,
    sh.full_name,
    SUM(sd.units * g.unit_cost) AS total_spend,
    RANK() OVER (ORDER BY SUM(sd.units * g.unit_cost) DESC) AS spend_rank
FROM shoppers sh
JOIN sales s
    ON sh.shopper_id = s.shopper_id
JOIN sale_details sd
    ON s.sale_id = sd.sale_id
JOIN goods g
    ON sd.good_id = g.good_id
GROUP BY sh.shopper_id, sh.full_name
ORDER BY spend_rank;
```

**Explanation:** `GROUP BY` first produces one total per shopper. `RANK() OVER (ORDER BY ... DESC)` then numbers the shoppers from highest spender to lowest. Unlike `ROW_NUMBER`, `RANK` gives tied shoppers the same rank and skips the next number.

**Expected result (5 rows):**

| SHOPPER_ID | FULL_NAME | TOTAL_SPEND | SPEND_RANK |
|---|---|---|---|
| 1 | Claude Jean | 28500 | 1 |
| 4 | Mukamana Diane | 28400 | 2 |
| 5 | Habimana Patrick | 20900 | 3 |
| 2 | Uwase Alice | 17700 | 4 |
| 3 | Niyonzima Eric | 16700 | 5 |

**Business interpretation:** A full leaderboard of customers. The top two are separated by only 100, while the bottom two are close together as well, which suggests three natural tiers: top, middle and lower spenders.

---

#### Query 5.2 – Number each shopper's sales in the order placed (`ROW_NUMBER`)

```sql
SELECT
    s.shopper_id,
    s.sale_id,
    s.sale_date,
    ROW_NUMBER() OVER (
        PARTITION BY s.shopper_id
        ORDER BY s.sale_date
    ) AS sale_sequence
FROM sales s
ORDER BY s.shopper_id, sale_sequence;
```

**Explanation:** `PARTITION BY shopper_id` restarts the numbering for each shopper, and `ORDER BY sale_date` decides the order inside each group. The result is "this was the shopper's 1st, 2nd, 3rd purchase".

**Expected result (15 rows):**

| SHOPPER_ID | SALE_ID | SALE_DATE | SALE_SEQUENCE |
|---|---|---|---|
| 1 | 1 | 2026-08-01 | 1 |
| 1 | 6 | 2026-08-08 | 2 |
| 1 | 11 | 2026-08-20 | 3 |
| 2 | 2 | 2026-08-02 | 1 |
| 2 | 8 | 2026-08-12 | 2 |
| 2 | 12 | 2026-08-22 | 3 |
| 3 | 3 | 2026-08-03 | 1 |
| 3 | 7 | 2026-08-10 | 2 |
| 3 | 13 | 2026-08-25 | 3 |
| 4 | 4 | 2026-08-05 | 1 |
| 4 | 10 | 2026-08-17 | 2 |
| 4 | 15 | 2026-08-30 | 3 |
| 5 | 5 | 2026-08-06 | 1 |
| 5 | 9 | 2026-08-15 | 2 |
| 5 | 14 | 2026-08-27 | 3 |

**Business interpretation:** This separates first-time purchases from repeat purchases. Every shopper reached a third purchase in August, which indicates good repeat business and makes it easy to compare first vs. later basket sizes.

---

#### Query 5.3 – Running total of revenue over time (`SUM ... OVER`)

```sql
SELECT
    s.sale_id,
    s.sale_date,
    SUM(sd.units * g.unit_cost) AS sale_revenue,
    SUM(SUM(sd.units * g.unit_cost)) OVER (
        ORDER BY s.sale_date, s.sale_id
    ) AS running_total_revenue
FROM sales s
JOIN sale_details sd
    ON s.sale_id = sd.sale_id
JOIN goods g
    ON sd.good_id = g.good_id
GROUP BY s.sale_id, s.sale_date
ORDER BY s.sale_date, s.sale_id;
```

**Explanation:** The inner `SUM(units × unit_cost)` with `GROUP BY` gives the revenue of each sale. The outer `SUM(...) OVER (ORDER BY sale_date, sale_id)` adds each sale's revenue to everything before it, producing a cumulative total. Adding `sale_id` to the ordering makes the result deterministic if two sales fall on the same day.

**Expected result (15 rows):**

| SALE_ID | SALE_DATE | SALE_REVENUE | RUNNING_TOTAL_REVENUE |
|---|---|---|---|
| 1 | 2026-08-01 | 14500 | 14500 |
| 2 | 2026-08-02 | 8600 | 23100 |
| 3 | 2026-08-03 | 6000 | 29100 |
| 4 | 2026-08-05 | 5800 | 34900 |
| 5 | 2026-08-06 | 11500 | 46400 |
| 6 | 2026-08-08 | 6500 | 52900 |
| 7 | 2026-08-10 | 4200 | 57100 |
| 8 | 2026-08-12 | 5500 | 62600 |
| 9 | 2026-08-15 | 7400 | 70000 |
| 10 | 2026-08-17 | 16000 | 86000 |
| 11 | 2026-08-20 | 7500 | 93500 |
| 12 | 2026-08-22 | 3600 | 97100 |
| 13 | 2026-08-25 | 6500 | 103600 |
| 14 | 2026-08-27 | 2000 | 105600 |
| 15 | 2026-08-30 | 6600 | 112200 |

**Business interpretation:** Total revenue for August is **112,200**. About 62% of it (70,000) arrived by 15 August and about 38% (42,200) in the second half of the month, so sales slowed slightly toward month-end. The single biggest sale was sale 10 (16,000), and the smallest was sale 14 (2,000). This is only 15 sales, so it shows a pattern to monitor, not a firm trend.

---

#### Query 5.4 – Days between current and previous sale (`LAG`)

```sql
SELECT
    shopper_id,
    sale_id,
    sale_date,
    prev_sale_date,
    sale_date - prev_sale_date AS days_since_last_sale
FROM (
    SELECT
        s.shopper_id,
        s.sale_id,
        s.sale_date,
        LAG(s.sale_date) OVER (
            PARTITION BY s.shopper_id
            ORDER BY s.sale_date
        ) AS prev_sale_date,
        COUNT(*) OVER (PARTITION BY s.shopper_id) AS sale_count
    FROM sales s
) t
WHERE sale_count > 1
  AND prev_sale_date IS NOT NULL
ORDER BY shopper_id, sale_date;
```

**Explanation:** The inner query uses `LAG(sale_date)` within each shopper (`PARTITION BY shopper_id`) to fetch that shopper's previous purchase date, and `COUNT(*) OVER (...)` to count how many sales the shopper has. The outer query keeps only shoppers with more than one sale, drops each shopper's first sale (which has no previous date) and subtracts the dates. In Oracle, subtracting two `DATE` values returns the difference in days.

**Expected result (10 rows):**

| SHOPPER_ID | SALE_ID | SALE_DATE | PREV_SALE_DATE | DAYS_SINCE_LAST_SALE |
|---|---|---|---|---|
| 1 | 6 | 2026-08-08 | 2026-08-01 | 7 |
| 1 | 11 | 2026-08-20 | 2026-08-08 | 12 |
| 2 | 8 | 2026-08-12 | 2026-08-02 | 10 |
| 2 | 12 | 2026-08-22 | 2026-08-12 | 10 |
| 3 | 7 | 2026-08-10 | 2026-08-03 | 7 |
| 3 | 13 | 2026-08-25 | 2026-08-10 | 15 |
| 4 | 10 | 2026-08-17 | 2026-08-05 | 12 |
| 4 | 15 | 2026-08-30 | 2026-08-17 | 13 |
| 5 | 9 | 2026-08-15 | 2026-08-06 | 9 |
| 5 | 14 | 2026-08-27 | 2026-08-15 | 12 |

**Business interpretation:** Shoppers return roughly every **10.7 days** on average (107 days across 10 gaps), with gaps ranging from 7 to 15 days. That is close to a weekly-to-fortnightly shopping habit, so promotions and restocking could be planned on a roughly 10-day cycle. Niyonzima Eric's 15-day gap is the longest and is worth watching as a possible sign of a customer drifting away.

---

## 5. Overall Business Insights

- **Total revenue:** 112,200 across 15 sales, about 7,480 per sale on average.
- **Customer concentration:** Claude Jean and Mukamana Diane generate about half of all revenue.
- **Loyalty:** All 5 shoppers made 3 purchases each, with a typical gap of about 10–11 days.
- **Sales pattern:** Revenue was stronger in the first half of August (70,000) than in the second half (42,200).
- **Product mix:** Staples such as rice, milk and orange juice are bought repeatedly and drive much of the revenue.

---

## 6. Challenges and Resolutions

> *Edit this section so it reflects what you actually experienced. The points below are the difficulties this script is most likely to raise.*

| Challenge | Resolution |
|---|---|
| **Calculating revenue** – the price is in `goods` and the quantity is in `sale_details`, so no single table holds the amount spent. | Joined all four tables and calculated `units * unit_cost` in the query. |
| **Nested aggregation for the running total (Query 5.3)** – I needed a cumulative sum of a per-sale sum. | Used `GROUP BY` for the per-sale revenue and wrapped it in `SUM(SUM(...)) OVER (...)`, since window functions run after grouping. |
| **Reusing the same total twice in the CTE query (Query 4.1)** – I needed both the per-shopper total and the average of those totals. | Put the totals in a CTE (`shopper_totals`) so it could be referenced in both the main query and the subquery. |
| **Choosing between `RANK` and `ROW_NUMBER`** – both number rows but handle ties differently. | Used `RANK` for the spend leaderboard (ties share a rank) and `ROW_NUMBER` for the purchase sequence (each sale needs a unique number). |
| **Dates in Oracle** – date literals and date formats differ between systems, and subtracting dates returns a number of days. | Used the `DATE 'YYYY-MM-DD'` literal for inserts and simple date subtraction to get days between sales. |
| **Re-running the script** – tables already exist on the second run and foreign keys block dropping in the wrong order. | Dropped tables child-first (`sale_details`, `sales`, `goods`, `shoppers`) before re-running. |

---

## 7. Repository Contents

```
assignment_1_your_name-your_id/
├── README.md
├── sunrise_supermarket_v2.sql
└── screenshots/          (optional: query result screenshots)
```
