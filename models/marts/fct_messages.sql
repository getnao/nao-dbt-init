{{ config(materialized='table') }}

with messages_enriched as (
    select
        message_id,
        thread_id,
        message_timestamp,
        snippet,
        size_estimate,
        
        -- Extract sender information from payload
        JSON_VALUE(payload, '$.headers[0].value') as sender_email,
        
        -- Extract recipient information
        JSON_VALUE(payload, '$.headers[1].value') as recipient_email,
        
        -- Extract subject
        JSON_VALUE(payload, '$.headers[2].value') as subject,
        
        -- Extract date from headers (alternative to internal date)
        JSON_VALUE(payload, '$.headers[3].value') as date_header,
        
        -- Check if message is sent or received (based on labels)
        case 
            when JSON_VALUE(label_ids) like '%SENT%' then 'sent'
            when JSON_VALUE(label_ids) like '%INBOX%' then 'received'
            else 'other'
        end as message_direction,
        
        -- Extract message body length
        length(snippet) as snippet_length,
        
        -- Date dimensions
        date(message_timestamp) as message_date,
        extract(year from message_timestamp) as message_year,
        extract(month from message_timestamp) as message_month,
        extract(dayofweek from message_timestamp) as message_day_of_week,
        extract(hour from message_timestamp) as message_hour,
        
        -- Time-based flags
        case 
            when extract(hour from message_timestamp) between 9 and 17 then 'business_hours'
            when extract(hour from message_timestamp) between 18 and 22 then 'evening'
            else 'off_hours'
        end as time_category,
        
        case 
            when extract(dayofweek from message_timestamp) in (1, 7) then 'weekend'
            else 'weekday'
        end as day_type,
        
        extracted_at
        
    from {{ ref('stg_messages') }}
    where message_timestamp is not null
),

final as (
    select
        message_id,
        thread_id,
        message_timestamp,
        message_date,
        message_year,
        message_month,
        message_day_of_week,
        message_hour,
        time_category,
        day_type,
        sender_email,
        recipient_email,
        subject,
        snippet,
        snippet_length,
        size_estimate,
        message_direction,
        extracted_at,
        
        -- Add row number for deduplication if needed
        row_number() over (partition by message_id order by extracted_at desc) as rn
        
    from messages_enriched
)

select * except(rn)
from final
where rn = 1  -- Keep only the latest version of each message