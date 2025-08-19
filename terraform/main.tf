terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.30"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

variable "project_id" {}
variable "region" { default = "us-central1" }
variable "location" { default = "US" }

# Enable core services
resource "google_project_service" "services" {
  for_each = toset([
    "run.googleapis.com",
    "bigquery.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudscheduler.googleapis.com",
    "secretmanager.googleapis.com",
    "storage.googleapis.com"
  ])
  project = var.project_id
  service = each.key
}

# GCS bucket (raw/normalized landing)
resource "google_storage_bucket" "fin_raw" {
  name                        = "${var.project_id}-fin-etl-raw"
  location                    = var.location
  uniform_bucket_level_access = true
  lifecycle_rule {
    action { type = "Delete" }
    condition { age = 30 } # auto-clean after 30 days
  }
}

# BigQuery dataset
resource "google_bigquery_dataset" "fin_analytics" {
  dataset_id                 = "fin_analytics"
  location                   = var.location
  delete_contents_on_destroy = false
}

# Service Account for jobs
resource "google_service_account" "etl" {
  account_id   = "fin-etl-job-sa"
  display_name = "Fin ETL Job Runtime"
}

# Minimal IAM (logs + bq job + data editor)
resource "google_project_iam_member" "log_writer" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_project_iam_member" "bq_job_user" {
  project = var.project_id
  role    = "roles/bigquery.jobUser"
  member  = "serviceAccount:${google_service_account.etl.email}"
}
resource "google_project_iam_member" "bq_data_editor" {
  project = var.project_id
  role    = "roles/bigquery.dataEditor"
  member  = "serviceAccount:${google_service_account.etl.email}"
}

# Allow ETL SA to write objects to the bucket
resource "google_storage_bucket_iam_member" "etl_bucket_writer" {
  bucket = google_storage_bucket.fin_raw.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.etl.email}"
}

# (Optional, tighter) dataset-scoped editor
resource "google_bigquery_dataset_access" "etl_dataset_editor" {
  dataset_id    = google_bigquery_dataset.fin_analytics.dataset_id
  role          = "roles/bigquery.dataEditor"
  user_by_email = google_service_account.etl.email
}

output "bucket_name" { value = google_storage_bucket.fin_raw.name }
output "dataset_id" { value = google_bigquery_dataset.fin_analytics.dataset_id }
output "etl_sa_email" { value = google_service_account.etl.email }