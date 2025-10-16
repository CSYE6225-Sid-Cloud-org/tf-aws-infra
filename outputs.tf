# VPC Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = aws_vpc.this.cidr_block
}

output "internet_gateway_id" {
  description = "Internet Gateway ID"
  value       = aws_internet_gateway.this.id
}

# Availability Zone Outputs
output "availability_zones_used" {
  description = "List of AZs used"
  value       = distinct([for s in local.public_subnets : s.az])
}

output "total_availability_zones" {
  description = "Total AZs used"
  value       = length(distinct([for s in local.public_subnets : s.az]))
}

output "subnets_per_az" {
  description = "Subnets per AZ"
  value       = local.subnets_per_az
}

# Subnet Outputs
output "requested_subnet_pairs" {
  description = "Subnet pairs requested"
  value       = local.requested_subnet_pairs
}

output "total_subnets_created" {
  description = "Total subnets created"
  value       = local.total_subnets_needed
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = [for s in aws_subnet.public : s.id]
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = [for s in aws_subnet.private : s.id]
}

output "public_subnets_by_az" {
  description = "Public subnets grouped by AZ"
  value = {
    for az in distinct([for s in aws_subnet.public : s.availability_zone]) :
    az => [
      for s in aws_subnet.public : {
        id   = s.id
        cidr = s.cidr_block
      } if s.availability_zone == az
    ]
  }
}

output "private_subnets_by_az" {
  description = "Private subnets grouped by AZ"
  value = {
    for az in distinct([for s in aws_subnet.private : s.availability_zone]) :
    az => [
      for s in aws_subnet.private : {
        id   = s.id
        cidr = s.cidr_block
      } if s.availability_zone == az
    ]
  }
}

output "subnet_distribution" {
  description = "Subnet distribution across AZs"
  value = {
    for az in distinct([for s in local.public_subnets : s.az]) : az => {
      public_subnets = [
        for k, s in local.public_subnets : {
          index = k
          cidr  = cidrsubnet(var.vpc_cidr, local.final_newbits, s.cidr_index)
        } if s.az == az
      ]
      private_subnets = [
        for k, s in local.private_subnets : {
          index = k
          cidr  = cidrsubnet(var.vpc_cidr, local.final_newbits, s.cidr_index)
        } if s.az == az
      ]
    }
  }
}

output "subnet_configuration" {
  description = "Subnet config details"
  value = {
    newbits_used            = local.final_newbits
    newbits_requested       = var.subnet_newbits
    newbits_minimum         = local.min_newbits
    total_subnets           = local.total_subnets_needed
    subnet_pairs            = local.requested_subnet_pairs
    available_azs_in_region = length(local.available_azs)
  }
}

# Route Table Outputs
output "public_route_table_id" {
  description = "Public route table ID"
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "Private route table ID"
  value       = aws_route_table.private.id
}

# AMI Outputs
output "ami_id_used" {
  description = "AMI ID used for EC2 instance"
  value       = local.ami_to_use
}

output "ami_name" {
  description = "Name of AMI used"
  value       = var.ami_id != "" ? "Custom AMI (user-specified)" : data.aws_ami.webapp.name
}

output "ami_creation_date" {
  description = "AMI creation date"
  value       = var.ami_id != "" ? "N/A (custom AMI)" : data.aws_ami.webapp.creation_date
}

output "ami_description" {
  description = "AMI description"
  value       = var.ami_id != "" ? "N/A" : data.aws_ami.webapp.description
}

# EC2 Outputs
output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.webapp.id
}

output "instance_public_ip" {
  description = "EC2 public IP"
  value       = aws_instance.webapp.public_ip
}

output "instance_private_ip" {
  description = "EC2 private IP"
  value       = aws_instance.webapp.private_ip
}

output "instance_state" {
  description = "EC2 instance state"
  value       = aws_instance.webapp.instance_state
}

output "application_url" {
  description = "Application health check URL"
  value       = "http://${aws_instance.webapp.public_ip}:8080/healthz"
}

output "application_api_url" {
  description = "Application API base URL"
  value       = "http://${aws_instance.webapp.public_ip}:8080"
}

output "ssh_command" {
  description = "SSH command to connect"
  value       = var.key_name != "" ? "ssh -i ${var.key_name}.pem ubuntu@${aws_instance.webapp.public_ip}" : "No SSH key configured"
}

output "application_security_group_id" {
  description = "Application security group ID"
  value       = aws_security_group.application.id
}