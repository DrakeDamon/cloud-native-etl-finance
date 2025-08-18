# Terraform mini-pack
export TF_VAR_project_id=$GCP_PROJECT_ID
cd terraform
terraform init
terraform plan -out plan.tfplan
terraform apply plan.tfplan