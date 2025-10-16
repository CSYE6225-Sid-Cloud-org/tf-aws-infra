variable "region" {
  description = "AWS region to deploy into"
  type        = string
}

variable "profile" {
  description = "The AWS CLI profile to use"
  type        = string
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
  description = "Optional explicit AZ names to use"
  type        = list(string)
  default     = []
}

variable "az_count" {
  description = "How many AZs to use. Set to 0 to use all available AZs."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 0
    error_message = "az_count must be 0 or greater."
  }
}

variable "subnet_newbits" {
  description = "Bits to add to VPC mask for subnet sizing. Set to 0 for auto-calc."
  type        = number
  default     = 4

  validation {
    condition     = var.subnet_newbits >= 0 && var.subnet_newbits <= 16
    error_message = "subnet_newbits must be 0-16."
  }
}

variable "map_public_ip_on_launch" {
  description = "Whether instances in public subnets get public IP"
  type        = bool
  default     = true
}

variable "public_route_cidr" {
  description = "Destination CIDR for public default route"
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

# EC2 Variables
variable "ami_id" {
  description = "AMI ID for EC2. Leave empty to auto-select latest csye6225 AMI."
  type        = string
  default     = ""
}

variable "ami_name_filter" {
  description = "Name pattern to find latest AMI"
  type        = string
  default     = "csye6225_*"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"

  validation {
    condition     = can(regex("^t2\\.|^t3\\.|^t3a\\.", var.instance_type))
    error_message = "Instance type must be t2, t3, or t3a family."
  }
}

variable "key_name" {
  description = "EC2 key pair name for SSH (optional)"
  type        = string
  default     = ""
}