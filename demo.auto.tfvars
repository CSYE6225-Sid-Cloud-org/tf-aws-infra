# ========================================
# DEMO ENVIRONMENT CONFIGURATION
# ========================================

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
db_host     = "csye6225.cuzmgak2eqkx.us-east-1.rds.amazonaws.com"
db_port     = 5432
db_dialect  = "postgres"
app_user    = "csye6225"
app_group   = "csye6225"

# DNS Configuration for DEMO
domain_name = "siddhanth-pai.me"
subdomain   = "demo"

# Auto Scaling Configuration
asg_min_size                  = 2
asg_max_size                  = 5
asg_desired_capacity          = 2
asg_cooldown                  = 60
asg_health_check_grace_period = 300

# Scaling Thresholds
scale_up_cpu_threshold   = 5
scale_down_cpu_threshold = 3

# Lambda & Email Configuration done
lambda_from_email = "noreply@siddhanth-pai.me"
sendgrid_api_key  = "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" # Replace with your key

# SSL Configuration (Assignment 9)
enable_https = true

tags = {
  Environment = "demo"
  Owner       = "Siddhanth Pai"
  Course      = "CSYE6225"
  Assignment  = "9"
  ManagedBy   = "Terraform"
}