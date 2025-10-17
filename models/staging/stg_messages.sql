{{ config(materialized='view') }}

with messages_base as (
    select
        id as message_id,
        threadId as thread_id,
        _airbyte_extracted_at as extracted_at
    from {{ source('airbyte_gmail', 'messages') }}
),

messages_details as (
    select
        id as message_id,
        payload,
        snippet,
        labelIds as label_ids,
        threadId as thread_id,
        historyId as history_id,
        cast(internalDate as int64) as internal_date_timestamp,
        sizeEstimate as size_estimate
    from {{ source('airbyte_gmail', 'messages_details') }}
),

final as (
    select
        mb.message_id,
        mb.thread_id,
        md.payload,
        md.snippet,
        md.label_ids,
        md.history_id,
        -- Convert internal date from milliseconds to timestamp
        timestamp_millis(md.internal_date_timestamp) as message_timestamp,
        md.size_estimate,
        mb.extracted_at
    from messages_base mb
    left join messages_details md
        on mb.message_id = md.message_id
)

select * from final