# BigQuery Scheduled Query Setup
## Cloud-Native ETL Finance Pipeline

### Purpose
Configure daily refresh of the `fact_prices` analytical table with moving averages, returns, and technical indicators.

### Prerequisites
1. BigQuery infrastructure deployed with `./scripts/bq_bootstrap.sh`
2. Raw data loaded to `fact_prices_raw` table
3. BigQuery Scheduled Queries API enabled

### Setup Instructions

#### 1. Navigate to BigQuery Console
```
https://console.cloud.google.com/bigquery?project=YOUR_PROJECT_ID
```

#### 2. Create Scheduled Query
1. Click **"Scheduled Queries"** in the left navigation
2. Click **"+ CREATE SCHEDULED QUERY"**
3. Configure the query:

**Query Settings:**
- **Query Type**: Standard SQL
- **Query**: Copy contents from `sql/03_build_fact_prices.sql`
- **Destination**: Not needed (CREATE OR REPLACE handles this)

**Schedule Settings:**
- **Schedule**: Daily
- **Start Time**: 02:00 AM (after ETL pipeline completion)
- **Time Zone**: Your preferred timezone
- **Retry Policy**: Retry on failure (recommended)

**Advanced Settings:**
- **Query Priority**: Interactive (default)
- **Maximum Bytes Billed**: Set appropriate limit for cost control
- **Labels**: Add labels for tracking (e.g., `component:analytics`, `agent:c`)

#### 3. Recommended Schedule
```
Daily at 2:00 AM (after ETL pipeline runs at 1:00 AM)
```

#### 4. Notification Setup (Optional)
Configure email notifications for:
- Query failures
- Long-running queries (> 30 minutes)

### Query Description Template
```
Daily refresh of cryptocurrency analytical fact table with:
- Moving averages (7, 30, 90 days)
- Daily returns and volatility calculations  
- Technical indicators (golden cross, volume ratios)
- Risk metrics and performance attribution

This query processes the last 2 years of data from fact_prices_raw and 
creates a curated analytical table for business intelligence and reporting.
```

### Cost Optimization
- Query processes ~2 years of data with date partitioning
- Estimated cost: $0.01-0.10 per run (depending on data volume)
- Partitioned table scans minimize processing costs

### Monitoring
Monitor scheduled query execution in:
1. BigQuery Console → Scheduled Queries → Query History
2. Cloud Logging: Search for BigQuery scheduled query logs
3. Set up alerting for failed executions

### Alternative: Manual Execution
For testing or manual refresh:
```bash
bq query --use_legacy_sql=false --project_id=YOUR_PROJECT_ID < sql/03_build_fact_prices.sql
```

### Integration with ETL Pipeline
Ensure the scheduled query runs **after** the daily ETL pipeline:
1. ETL Pipeline: 1:00 AM daily (populate `fact_prices_raw`)
2. Scheduled Query: 2:00 AM daily (refresh `fact_prices`)
3. Dashboard Refresh: 3:00 AM daily (Looker Studio)

This ensures fresh analytical data is available for morning reports and dashboards.