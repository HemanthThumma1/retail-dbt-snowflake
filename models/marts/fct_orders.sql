with item_totals as (
    select
        order_id,
        sum(quantity) as total_units,
        sum(line_total) as order_total
    from {{ ref('stg_order_items') }}
    group by order_id
)

select
    orders.order_id,
    orders.customer_id,
    orders.order_date,
    orders.order_status,
    coalesce(item_totals.total_units, 0) as total_units,
    cast(coalesce(item_totals.order_total, 0) as decimal(18, 2)) as order_total
from {{ ref('stg_orders') }} as orders
left join item_totals
    on orders.order_id = item_totals.order_id
