with completed_sales as (
    select
        customer_id,
        count(*) as completed_order_count,
        sum(order_total) as completed_revenue,
        Max(order_date) as last_completed_order_date
    from {{ ref('fct_orders') }}
    where order_status = 'completed'
    group by customer_id
)
select
    customers.customer_id,
    customers.first_name,
    customers.last_name,
    coalesce(completed_sales.completed_order_count, 0) as completed_order_count,
    cast(coalesce(completed_sales.completed_revenue, 0) as decimal(18, 2))
        as completed_revenue,
    completed_sales.last_completed_order_date
from {{ ref('stg_customers') }} as customers
left join completed_sales
    on customers.customer_id = completed_sales.customer_id

select * from {{ ref('dim_customers') }}
