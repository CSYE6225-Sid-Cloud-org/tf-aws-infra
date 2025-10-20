# ---------------- VPC ----------------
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

# ------------- Availability Zones -------------
output "azs_used" {
  description = "List of AZs used"
  value       = local.base_azs
}

output "total_availability_zones" {
  description = "Total AZs used"
  value       = length(local.base_azs)
}

output "subnets_per_az" {
  description = "Count of subnets per AZ (public + private)"
  value       = local.subnets_per_az
}

# ---------------- Subnets ----------------
output "requested_subnet_pairs" {
  description = "Public/private subnet pairs requested"
  value       = local.requested_subnet_pairs
}

output "total_subnets_created" {
  description = "Total subnets created (public + private)"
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
  description = "Subnet distribution across AZs (calculated CIDRs)"
  value = {
    for az in distinct([for s in values(local.public_subnets) : s.az]) : az => {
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
  description = "Subnet sizing details"
  value = {
    newbits_used            = local.final_newbits
    newbits_requested       = var.subnet_newbits
    newbits_minimum         = local.min_newbits
    total_subnets           = local.total_subnets_needed
    subnet_pairs            = local.requested_subnet_pairs
    available_azs_in_region = length(local.available_azs)
  }
}

# ------------- Route Tables -------------
output "public_route_table_id" {
  description = "Public route table ID"
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "Private route table ID"
  value       = aws_route_table.private.id
}

# --------------- AMI / EC2 ---------------
output "resolved_ami_id" {
  description = "AMI ID resolved by SSM (fallback to latest by name)"
  value       = local.ami_id
}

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

output "application_url" {
  description = "Application health check URL"
  value       = "http://${aws_instance.webapp.public_ip}:${var.app_port}/healthz"
}

output "application_api_url" {
  description = "Application API base URL"
  value       = "http://${aws_instance.webapp.public_ip}:${var.app_port}"
}

output "ssh_command" {
  description = "SSH command to connect"
  value       = var.key_name != "" ? "ssh -i ${var.key_name}.pem ubuntu@${aws_instance.webapp.public_ip}" : "No SSH key configured"
}

output "application_security_group_id" {
  description = "Application security group ID"
  value       = aws_security_group.application.id
}
