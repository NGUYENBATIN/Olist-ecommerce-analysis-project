# Power BI Measures & Calculated Columns

All measures live in the **`01_Measure`** table of
[`Olist e-commerce performance dashboard.pbix`](../Dashboard/).
Tables keep the `public ` prefix from the PostgreSQL import (for example `'public fact_orders'`).

Metric definitions are explained in [`methodology.md`](methodology.md).

---

## Contents

1. [Model relationships](#model-relationships)
2. [Calculated columns](#calculated-columns)
3. [Sales measures](#sales-measures)
4. [Delivery & review measures](#delivery--review-measures)
5. [Cancellation measures](#cancellation-measures)
6. [Customer measures](#customer-measures)
7. [Helper table](#helper-table)

---

## Model Relationships

| From | To | Key |
|------|----|-----|
| `public fact_orders` | `public dim_customers` | `customer_unique_id` |
| `public fact_orders` | `public dim_date` | `order_date` → `date_day` |
| `public fact_order_items` | `public fact_orders` | `order_id` |
| `public fact_order_items` | `public dim_products` | `product_id` |
| `public fact_order_items` | `public dim_sellers` | `seller_id` |

Filters on `fact_orders` (year, state, status) flow to `fact_order_items`, so item-level measures respect the page slicers.

---

## Calculated Columns

### `public fact_orders`

**Delivery Status**: on time / late; BLANK when the delivery date is missing (8 orders), so these orders are not counted as late.

```DAX
Delivery Status =
IF(
    ISBLANK('public fact_orders'[on_time]),
    BLANK(),
    IF('public fact_orders'[on_time], "on time", "late")
)
```

> Visuals that use `Delivery Status` filter out `(Blank)`.

**order_date**: purchase date without time, used to join `dim_date`.

**Delivery Days**: days between purchase and delivery to the customer.

### `public fact_order_items`

**is_canceled**: 1 if the parent order was canceled.

```DAX
is_canceled =
IF(RELATED('public fact_orders'[order_status]) = "canceled", 1, 0)
```

---

## Sales Measures

| Measure | Format | Description |
|---------|--------|-------------|
| Revenue | Currency | Payment total of delivered orders |
| Delivered Orders | Whole number | Count of delivered orders |
| Avg Order Value | Currency | Revenue ÷ delivered orders |
| Item Revenue | Currency | Item price of delivered orders (excludes freight) |

```DAX
Revenue =
CALCULATE(
    SUM('public fact_orders'[payment_total]),
    'public fact_orders'[order_status] = "delivered"
)
```

```DAX
Delivered Orders =
CALCULATE(
    COUNTROWS('public fact_orders'),
    'public fact_orders'[order_status] = "delivered"
)
```

```DAX
Avg Order Value = DIVIDE([Revenue], [Delivered Orders])
```

```DAX
Item Revenue =
CALCULATE(
    SUM('public fact_order_items'[price]),
    'public fact_orders'[order_status] = "delivered"
)
```

---

## Delivery & Review Measures

| Measure | Format | Description |
|---------|--------|-------------|
| On-time Rate | % (2 dp) | On-time ÷ delivered orders with a delivery date |
| Late Delivery Rate | % (2 dp) | Late ÷ delivered orders with a delivery date |
| Freight Pct | % (1 dp) | Total freight ÷ total item value |
| Avg Review Score | Decimal | Mean review score |
| Low Review Share | % (2 dp) | Share of reviews with score ≤ 2 |
| Avg Delivery Days | Decimal (1 dp) | Mean delivery days |

```DAX
On-time Rate =
DIVIDE(
    CALCULATE(
        COUNTROWS('public fact_orders'),
        'public fact_orders'[order_status] = "delivered",
        'public fact_orders'[on_time] = TRUE()
    ),
    CALCULATE(
        COUNTROWS('public fact_orders'),
        'public fact_orders'[order_status] = "delivered",
        NOT ISBLANK('public fact_orders'[on_time])
    )
)
```

```DAX
Late Delivery Rate =
DIVIDE(
    CALCULATE(
        COUNTROWS('public fact_orders'),
        'public fact_orders'[order_status] = "delivered",
        'public fact_orders'[on_time] = FALSE(),
        NOT ISBLANK('public fact_orders'[order_delivered_customer_date])
    ),
    CALCULATE(
        COUNTROWS('public fact_orders'),
        'public fact_orders'[order_status] = "delivered",
        NOT ISBLANK('public fact_orders'[order_delivered_customer_date])
    )
)
```

```DAX
Freight Pct =
DIVIDE(
    CALCULATE(
        SUM('public fact_orders'[freight_total]),
        'public fact_orders'[order_status] = "delivered"
    ),
    CALCULATE(
        SUM('public fact_orders'[items_price]),
        'public fact_orders'[order_status] = "delivered"
    )
)
```

**Low Review Share** excludes orders with no review (`NOT ISBLANK(review_score)`). Without this filter, DAX treats a blank score as 0 and counts it as a low review, which inflates the share.

---

## Cancellation Measures

| Measure | Format | Description |
|---------|--------|-------------|
| Cancel Rate | % (2 dp) | Canceled ÷ all orders |
| Cancel Rate by State 100+ | % (2 dp) | Cancel Rate, only for groups with ≥ 100 orders |
| Category Orders | Whole number | Distinct orders per category |
| Cancel Rate by Category | % (2 dp) | Canceled ÷ distinct orders, item level |
| Cancel Rate by Category 100+ | % (2 dp) | Same, only for categories with ≥ 100 orders |

```DAX
Cancel Rate =
DIVIDE(
    CALCULATE(
        COUNTROWS('public fact_orders'),
        'public fact_orders'[order_status] = "canceled"
    ),
    COUNTROWS('public fact_orders')
)
```

```DAX
Cancel Rate by State 100+ =
IF(COUNTROWS('public fact_orders') >= 100, [Cancel Rate])
```

```DAX
Category Orders = DISTINCTCOUNT('public fact_order_items'[order_id])
```

```DAX
Cancel Rate by Category =
DIVIDE(
    CALCULATE(
        DISTINCTCOUNT('public fact_order_items'[order_id]),
        'public fact_order_items'[is_canceled] = 1
    ),
    DISTINCTCOUNT('public fact_order_items'[order_id])
)
```

```DAX
Cancel Rate by Category 100+ =
IF([Category Orders] >= 100, [Cancel Rate by Category])
```

> The ≥ 100 threshold is built into the measure instead of a visual filter. With a visual filter, the Top N filter ranked categories before the threshold was applied and the chart showed only 6 bars.

Cancel rate by **payment type** comes from the SQL view `v_cancel_by_payment`, because an order can use several payment types.

---

## Customer Measures

| Measure | Format | Description |
|---------|--------|-------------|
| Total Customers | Whole number | Customers with at least one non-canceled order |
| Repeat Customers | Whole number | Customers with 2+ non-canceled orders |
| One-time Customers | Whole number | Total − repeat |
| Repeat Purchase Rate | % (2 dp) | Repeat ÷ total |
| Customer Count | Whole number | Switches between one-time and repeat for the donut chart |

```DAX
Total Customers =
COUNTROWS(
    SUMMARIZE(
        FILTER(
            'public fact_orders',
            'public fact_orders'[order_status] <> "canceled"
        ),
        'public fact_orders'[customer_unique_id]
    )
)
```

```DAX
Repeat Customers =
VAR CustOrders =
    ADDCOLUMNS(
        SUMMARIZE(
            FILTER(
                'public fact_orders',
                'public fact_orders'[order_status] <> "canceled"
            ),
            'public fact_orders'[customer_unique_id]
        ),
        "@orders", CALCULATE(DISTINCTCOUNT('public fact_orders'[order_id]))
    )
RETURN
    COUNTROWS(FILTER(CustOrders, [@orders] >= 2))
```

```DAX
One-time Customers = [Total Customers] - [Repeat Customers]
```

```DAX
Repeat Purchase Rate = DIVIDE([Repeat Customers], [Total Customers])
```

```DAX
Customer Count =
SWITCH(
    SELECTEDVALUE('Customer Type'[Type]),
    "Repeat", [Repeat Customers],
    "One-time", [One-time Customers]
)
```

**Verified results:** Total 95,560 · Repeat 2,924 · One-time 92,636 · Rate 3.06%.

---

## Helper Table

**`Customer Type`**: a two-row table created with *Enter data*, used as the legend of the one-time vs repeat donut chart.

| Type |
|------|
| One-time |
| Repeat |

---

## SQL Views Used in Power BI

| View | Visual |
|------|--------|
| `v_cancel_by_payment` | Cancel Rate by Payment Type |
| `v_cohort_retention` | Cohort Retention heatmap |
| `v_seller_tiers` | Revenue Share by Seller Tier |
