use role accountadmin;


---------------- Databases --------------------------------------
create database if not exists supplychain_dev_db
    comment="Flowbridge supply chain - development database";

create database if not exists supplychain_prod_db
    comment="Flowbridge supply chain - production database";
------------------ Schemas- DEV -------------------------------------
-- schemas for dev
create schema if not exists supplychain_dev_db.bronze_sch
    comment='Raw Ingestion layer';

create schema if not exists supplychain_dev_db.silver_sch
    comment='Transformation layer';

create schema if not exists supplychain_dev_db.gold_sch
    comment='Aggregation layer';

create schema if not exists supplychain_dev_db.serving_sch
    comment='Serving layer';

    -- schemas for prod
create schema if not exists supplychain_prod_db.bronze_sch
    comment='Raw Ingestion layer';

create schema if not exists supplychain_prod_db.silver_sch
    comment='Transformation layer';

create schema if not exists supplychain_prod_db.gold_sch
    comment='Aggregation layer';

create schema if not exists supplychain_prod_db.serving_sch
    comment='Serving layer';

------------------------Ware houses-----------------------
-- shared across DEV -> PROD
-- pipeline WH - Snowpipe - Streams - Tasks - Dynamic Tables

create warehouse if not exists flowbridge_pipeline_wh
warehouse_size = 'x-small'
auto_suspend = 60
auto_resume = true
comment = 'Pipeline workloads - ingestion - transformation'; 

-- anyalytics WH - Streamlit - secure views - Reader account
create warehouse if not exists flowbridge_analytics_wh
warehouse_size = 'x-small'
auto_suspend = 60
auto_resume = true
comment = 'Pipeline workloads - streamlit - data sharing';

--------------------------------- Resource monitors -------------------------
-- Pipeline warehouse monitor
create or replace resource monitor flowbridge_pipeline_rm
with credit_quota = 20
frequency = monthly
start_timestamp = immediately
triggers
    on 75 percent do notify
    on 90 percent do notify
    on 100 percent do suspend;

-- analytics wh resource monitor
create or replace resource monitor flowbridge_analytics_wh_rm
with credit_quota = 20
frequency = monthly
start_timestamp = immediately
triggers
    on 75 percent do notify
    on 90 percent do notify
    on 100 percent do suspend;

-- assign monitors to warehouses
alter warehouse flowbridge_pipeline_wh set resource_monitor = flowbridge_pipeline_rm;
alter warehouse flowbridge_analytics_wh set resource_monitor = flowbridge_analytics_wh_rm;

---------------GRANT PRIVILEGES TO SYSADMIN ----------------------------
use role accountadmin;

grant execute task on account to role sysadmin;

grant usage on warehouse flowbridge_pipeline_wh to role sysadmin;
grant usage on warehouse flowbridge_analytics_wh to role sysadmin;

grant all privileges on database supplychain_dev_db to role sysadmin;
grant all privileges on database supplychain_prod_db to role sysadmin;

grant all privileges on all schemas 
    in database supplychain_dev_db to role sysadmin;

grant all privileges on all schemas 
    in database supplychain_prod_db to role sysadmin;


------------------------- VERIFY ----------------------------------------------
-- Run these to confirm everything was created correctly
show databases like 'supplychain_%';

show warehouses like 'flowbridge_%';

show resource monitors;

