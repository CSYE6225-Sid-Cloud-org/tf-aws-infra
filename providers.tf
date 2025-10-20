terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws    = { source = "hashicorp/aws", version = ">= 5.0" }
    random = { source = "hashicorp/random", version = ">= 3.5" }
  }
}

variable "aws_region" {
  description = "AWS region (e.g., us-east-1)"
  type        = string
}

provider "aws" {
  region = var.aws_region
}

# Discover available AZs dynamically
data "aws_availability_zones" "available" {
  state = "available"
}
