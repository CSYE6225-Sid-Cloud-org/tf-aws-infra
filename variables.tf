variable "region" {
  type    = string
  default = "us-east-1"
}

variable "aws_profile" {
  type    = string
  default = ""
}

variable "name_prefix" {
  type    = string
  default = "csye6225"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "az_names" {
  description = "Optional explicit list of AZ names to use"
  type        = list(string)
  default     = []
}

variable "az_count" {
  description = "How many AZs to use (each gets 1 public + 1 private)"
  type        = number
  default     = 3
}

variable "subnet_newbits" {
  description = "Newbits for cidrsubnet; 0 = auto"
  type        = number
  default     = 0
}

variable "map_public_ip_on_launch" {
  type    = bool
  default = true
}

variable "public_tier_tag" {
  type    = string
  default = "public"
}

variable "private_tier_tag" {
  type    = string
  default = "private"
}

variable "public_route_cidr" {
  type    = string
  default = "0.0.0.0/0"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "app_port" {
  type    = number
  default = 8080
}

variable "key_name" {
  type    = string
  default = ""
}

variable "ssm_latest_ami_parameter_name" {
  description = "SSM param with latest AMI ID (leave empty to ignore)"
  type        = string
  default     = "/images/webapp/latest-ami-id"
}

variable "ami_name_prefix" {
  description = "Prefix for fallback self-owned AMI search"
  type        = string
  default     = "csye6225_"
}

variable "db_name" {
  description = "RDS database name"
  type        = string
  default     = "csye6225"
}

variable "db_username" {
  description = "RDS master username"
  type        = string
  default     = "csye6225"
}

variable "domain_name" {
  description = "Root domain name registered in Route53"
  type        = string
  default     = "siddhanth-pai.me"
}

variable "subdomain" {
  description = "Subdomain prefix (leave empty for root domain)"
  type        = string
  default     = ""
}

# ========================================
# AUTO SCALING VARIABLES
# ========================================

variable "asg_min_size" {
  description = "Minimum number of instances in ASG"
  type        = number
  default     = 3
}

variable "asg_max_size" {
  description = "Maximum number of instances in ASG"
  type        = number
  default     = 5
}

variable "asg_desired_capacity" {
  description = "Desired number of instances in ASG"
  type        = number
  default     = 4
}

variable "asg_cooldown" {
  description = "Cooldown period in seconds between scaling activities"
  type        = number
  default     = 60
}

variable "asg_health_check_grace_period" {
  description = "Time in seconds to wait before checking instance health"
  type        = number
  default     = 300
}

variable "scale_up_cpu_threshold" {
  description = "CPU threshold (%) to trigger scale up"
  type        = number
  default     = 5
}

variable "scale_down_cpu_threshold" {
  description = "CPU threshold (%) to trigger scale down"
  type        = number
  default     = 3
}

# ========================================
# LAMBDA & EMAIL VARIABLES
# ========================================

variable "lambda_from_email" {
  description = "From email address for Lambda verification emails"
  type        = string
  default     = "noreply@siddhanth-pai.me"
}

variable "sendgrid_api_key" {
  description = "SendGrid API key (placeholder - using SES instead)"
  type        = string
  default     = "PLACEHOLDER_NOT_USED"
  sensitive   = true
}

# ========================================
# SSL CONFIGURATION
# ========================================

variable "enable_https" {
  description = "Enable HTTPS listener (requires valid SSL certificate in ACM)"
  type        = bool
  default     = false
}