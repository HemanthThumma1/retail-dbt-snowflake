select
    customer_id,
    trim(first_name) as first_name,
    trim(last_name) as last_name,
    cast(signup_date as date) as signup_date
from {{ ref('raw_customers') }}


select * from {{ ref('raw_customers') }}