#!/bin/bash
# BigQuery Query Execution Helper
# Usage: ./scripts/bq_query.sh [PROJECT_ID] [SQL_FILE]

set -e

PROJECT_ID="${1:-${GCP_PROJECT_ID:-$PROJECT_ID}}"
SQL_FILE="${2}"

if [ -z "$PROJECT_ID" ]; then
    echo "❌ PROJECT_ID is required. Usage: $0 [PROJECT_ID] [SQL_FILE]"
    echo "Or set environment variable: export GCP_PROJECT_ID=your-project-id"
    exit 1
fi

if [ -z "$SQL_FILE" ]; then
    echo "❌ SQL_FILE is required. Usage: $0 [PROJECT_ID] [SQL_FILE]"
    exit 1
fi

if [ ! -f "$SQL_FILE" ]; then
    echo "❌ SQL file not found: $SQL_FILE"
    exit 1
fi

echo "🔍 Executing SQL file: $SQL_FILE"
echo "📊 Using project: $PROJECT_ID"

# Read SQL file and execute with explicit project
bq query \
  --project_id="$PROJECT_ID" \
  --use_legacy_sql=false \
  "$(cat "$SQL_FILE")"