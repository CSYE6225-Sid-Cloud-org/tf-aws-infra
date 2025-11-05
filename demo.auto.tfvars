# ========================================
# DEMO ENVIRONMENT CONFIGURATION
# ========================================
# Automatically loaded when AWS_PROFILE=demo

region      = "us-east-1"
aws_profile = "demo"
name_prefix = "csye6225-demo"
vpc_cidr    = "10.10.0.0/16"
az_count    = 3

instance_type = "t3.micro"
app_port      = 8080
key_name      = "csye6225-key"

ssm_latest_ami_parameter_name = "/images/webapp/latest-ami-id"
ami_name_prefix               = "csye6225_"

db_name     = "csye6225"
db_username = "csye6225"

domain_name = "siddhanth-pai.me"
subdomain   = ""

tags = {
  Environment = "demo"
  Owner       = "Siddhanth Pai"
  Course      = "CSYE6225"
  Assignment  = "7"
  ManagedBy   = "Terraform"
}