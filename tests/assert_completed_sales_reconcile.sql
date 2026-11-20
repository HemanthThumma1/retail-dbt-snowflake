-- A singular data test passes when this query returns zero rows.
with sales_from_lines as (
    select
        orders.customer_id,
        count(distinct orders.order_id) as order_count,
        sum(items.line_total) as revenue
    from {{ ref('stg_orders') }} as orders
    left join {{ ref('stg_order_items') }} as items
        on orders.order_id = items.order_id
    where orders.order_status = 'completed'
    group by orders.customer_id
),

expected as (
    select
        customers.customer_id,
        coalesce(sales_from_lines.order_count, 0) as order_count,
        coalesce(sales_from_lines.revenue, 0) as revenue
    from {{ ref('stg_customers') }} as customers
    left join sales_from_lines
        on customers.customer_id = sales_from_lines.customer_id
)

select coalesce(expected.customer_id, actual.customer_id) as customer_id
from expected
full outer join {{ ref('mart_customer_sales') }} as actual
    on expected.customer_id = actual.customer_id
where expected.customer_id is null
    or actual.customer_id is null
    or expected.order_count <> actual.completed_order_count
    or expected.revenue <> actual.completed_revenue
