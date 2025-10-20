variable "region" {
  description = "AWS region to deploy into (e.g., us-east-1)"
  type        = string
}

variable "profile" {
  description = "AWS CLI profile for the provider"
  type        = string
  default     = "" # empty means: let AWS SDK env/role decide
}

variable "name_prefix" {
  description = "Short prefix to make names unique across multiple VPCs"
  type        = string
  default     = "Terraform-cloud-sid"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC (non-overlapping per VPC)"
  type        = string
  default     = "10.10.0.0/16"
  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block."
  }
}

variable "enable_dns_support" {
  description = "Enable DNS support on the VPC"
  type        = bool
  default     = true
}

variable "enable_dns_hostnames" {
  description = "Enable DNS hostnames on the VPC"
  type        = bool
  default     = true
}

variable "az_names" {
  description = "Optional explicit AZ names to use (leave empty to auto-select)"
  type        = list(string)
  default     = []
}

variable "az_count" {
  description = "How many AZs to use. 0 = use all available in the region."
  type        = number
  default     = 3
  validation {
    condition     = var.az_count >= 0
    error_message = "az_count must be 0 or greater."
  }
}

variable "subnet_newbits" {
  description = "Bits to add to VPC mask for subnet sizing (e.g., 4 => /20 from /16)"
  type        = number
  default     = 4
  validation {
    condition     = var.subnet_newbits >= 1 && var.subnet_newbits <= 16
    error_message = "subnet_newbits must be 1-16."
  }
}

variable "map_public_ip_on_launch" {
  description = "Whether instances in public subnets get public IPs"
  type        = bool
  default     = true
}

variable "public_route_cidr" {
  description = "Destination CIDR for the public default route"
  type        = string
  default     = "0.0.0.0/0"
}

variable "public_tier_tag" {
  description = "Tier tag for public subnets"
  type        = string
  default     = "public"
}

variable "private_tier_tag" {
  description = "Tier tag for private subnets"
  type        = string
  default     = "private"
}

variable "tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}

# ---------------------
# EC2 & AMI resolution
# ---------------------

# Primary mechanism: SSM parameter where CI publishes the latest AMI ID.
variable "ssm_latest_ami_parameter_name" {
  description = "SSM parameter path that stores the latest AMI ID (written by CI after Packer build)"
  type        = string
  default     = "/images/webapp/latest-ami-id"
}

# Optional manual override. If non-empty and matches ami-*, it wins.
variable "ami_id" {
  description = "Override AMI ID for EC2. Leave empty to auto-resolve from SSM/fallback."
  type        = string
  default     = ""
  validation {
    condition     = var.ami_id == "" || can(regex("^ami-[0-9a-f]{8,}$", var.ami_id))
    error_message = "ami_id must be empty or a valid AMI id like ami-0abc1234..."
  }
}

# Fallback lookup if SSM isn't present: find most recent AMI by name prefix.
variable "ami_name_prefix" {
  description = "Fallback AMI name prefix for lookup when SSM parameter is missing"
  type        = string
  default     = "webapp_"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
  validation {
    condition     = can(regex("^(t2|t3|t3a)\\.", var.instance_type))
    error_message = "Instance type must be t2, t3, or t3a family."
  }
}

variable "key_name" {
  description = "EC2 key pair name for SSH (optional)"
  type        = string
  default     = ""
}

# App port needed for the security group (Assignment 5 rubric)
variable "app_port" {
  description = "Application listening port"
  type        = number
  default     = 8080
  validation {
    condition     = var.app_port > 0 && var.app_port < 65536
    error_message = "app_port must be a valid TCP port."
  }
}
