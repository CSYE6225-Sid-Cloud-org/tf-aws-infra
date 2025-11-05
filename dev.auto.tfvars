# ========================================
# DEV ENVIRONMENT CONFIGURATION
# ========================================
# Automatically loaded when AWS_PROFILE=dev

region      = "us-east-1"
aws_profile = "dev"
name_prefix = "csye6225-dev"
vpc_cidr    = "10.0.0.0/16"
az_count    = 3

instance_type = "t3.micro"
app_port      = 8080
key_name      = "csye6225-key"

ssm_latest_ami_parameter_name = "/images/webapp/latest-ami-id"
ami_name_prefix               = "csye6225_"

db_name     = "csye6225"
db_username = "csye6225"

# FIXED: Use root domain with subdomain prefix
domain_name = "siddhanth-pai.me"
subdomain   = "dev"

tags = {
  Environment = "development"
  Owner       = "Siddhanth Pai"
  Course      = "CSYE6225"
  Assignment  = "7"
  ManagedBy   = "Terraform"
}