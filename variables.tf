variable "region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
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
  description = "Optional explicit AZ names to use (e.g., [\"us-east-1a\",\"us-east-1b\",\"us-east-1c\"])"
  type        = list(string)
  default     = []
}

variable "az_count" {
  description = "How many AZs to use when az_names is not provided (assignment requires 3)"
  type        = number
  default     = 3
}

variable "subnet_newbits" {
  description = "Bits to add to VPC mask for subnet sizing"
  type        = number
  default     = 4
}

variable "map_public_ip_on_launch" {
  description = "Whether instances in public subnets get a public IP by default"
  type        = bool
  default     = true
}

variable "public_route_cidr" {
  description = "Destination CIDR for the public default route"
  type        = string
  default     = "0.0.0.0/0"
}

variable "public_tier_tag" {
  description = "Value for the Tier tag on public subnets"
  type        = string
  default     = "public"
}

variable "private_tier_tag" {
  description = "Value for the Tier tag on private subnets"
  type        = string
  default     = "private"
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
