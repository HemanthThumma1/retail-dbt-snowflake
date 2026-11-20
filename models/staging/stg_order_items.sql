select
    order_item_id,
    order_id,
    trim(product_name) as product_name,
    cast(quantity as integer) as quantity,
    cast(unit_price as decimal(12, 2)) as unit_price,
    cast(quantity * cast(unit_price as decimal(12, 2)) as decimal(18, 2)) as line_total
from {{ ref('raw_order_items') }}
