-- A singular data test passes when this query returns zero rows.

with expected as (
    select
        customer_id,
        max(order_date) as expected_date
    from {{ ref('stg_orders') }}
    where order_status = 'completed'
    group by customer_id
)

select
    actual.customer_id,
    actual.last_completed_order_date,
    expected.expected_date
from {{ ref('mart_customer_sales') }} as actual
left join expected
    on actual.customer_id = expected.customer_id
where actual.last_completed_order_date is distinct from expected.expected_date
