-- script  : 02_bronze/bronze.sql
-- purpose : Bronze layer - storage Integration, File format.
--            external stage, RAW_ORDERS table, snowpipe
-- Run as : ACCOUNTADMIN --> Then SYSADMIN
--------------------------------------------------------------------

--------------------------- ENVIRONMENT -------------------------------
use database supplychain_dev_db;
------------------------------ STORAGE INTEGRATION -- Run as ACCOUNTADMIN -----------------

use role accountadmin;

-- storage Integration
create or replace storage integration flowbridge_adls_integration
    type = external_stage
    storage_provider = 'azure'
    enabled = true
    azure_tenant_id = 'f661fe12-ed1e-41b6-96ce-da7018d11439'
    storage_allowed_locations = (
        'azure://flowbridgeadlsgen2.blob.core.windows.net/supply-chain-raw-dev/',
        'azure://flowbridgeadlsgen2.blob.core.windows.net/supply-chain-raw-prod/'
    );

desc integration flowbridge_adls_integration;

-- grant to sysadmin
grant usage on integration flowbridge_adls_integration to role sysadmin;

------------------------- Notification Integartion (Event Grid+ storage Queue) -----------
-- step 1: create storage queue
-- step 2 : Create event grid subscription

create or replace notification integration flowbridge_azure_notifications_int
    enabled = true
    type = queue
    notification_provider =  azure_storage_queue
    azure_storage_queue_primary_uri = 'https://flowbridgeadlsgen2.queue.core.windows.net/flowbridge-supply-chain-queue'
    azure_tenant_id = 'f661fe12-ed1e-41b6-96ce-da7018d11439';


desc integration flowbridge_azure_notifications_int;

grant usage on integration flowbridge_azure_notifications_int to role sysadmin;

 ---------------------- Switch to SYSADMIN ----------

use role sysadmin;
use database supplychain_dev_db;
use schema supplychain_dev_db.bronze_sch;
use warehouse flowbridge_pipeline_wh;

---------------------- File format ---------------------------

create file format if not exists bronze_sch.json_file_format
    type = 'json'
    strip_outer_array = true
    comment = 'JSON file format for flowbridge project';

describe file format bronze_sch.json_file_format;

------------------ EXTERNAL STAGE -------------------------------
create stage if not exists bronze_sch.adls_raw_stage
    url = 'azure://flowbridgeadlsgen2.blob.core.windows.net/supply-chain-raw-dev/'
    storage_integration = flowbridge_adls_integration
    file_format = bronze_sch.json_file_format
    comment = 'External stage - ADLS Gen2 Dev container';

list @bronze_sch.adls_raw_stage;

create or replace transient table bronze_sch.raw_orders (
    raw_data variant,
    ingested_at timestamp_ntz default current_timestamp(),
    file_name string,
    file_row_number number,
    load_id string default uuid_string()
) comment = 'Bronaze layer  - raw JSON supply chain orders for FlowBridge';

-- SNOWPIPE
--  Auto-Ingest triggered by azure event grid on file arrival

create pipe if not exists bronze_sch.supply_chain_pipe
    auto_ingest = true
    integration = flowbridge_azure_notifications_int
    comment = 'Snowpipe -  auto ingest json files from ADLS Gen2'
as 
    copy into bronze_sch.raw_orders(
        raw_data,
        file_name,
        file_row_number
    )
from (
    select 
    $1,
    metadata$filename,
    metadata$file_row_number
        
    from @bronze_sch.adls_raw_stage
) file_format = (format_name = 'bronze_sch.json_file_format');


-- verify
show pipes;

-- check pipeline status
select system$pipe_status('bronze_sch.supply_chain_pipe');
-- after file landed check data loaded or NOT
-- since our 3 files landed before snowpipe was created. Event grid missed them. You need to manually refresh.
alter pipe bronze_sch.supply_chain_pipe refresh;

select * from bronze_sch.raw_orders;

-- check ingestion history
select *
    from table(information_schema.copy_history(
        table_name => 'raw_orders',
        start_time => dateadd(hours, -1, current_timestamp())
    ));