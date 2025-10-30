# -------------------------
# VPC & Routing
# -------------------------
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.this.cidr_block
}

output "igw_id" {
  description = "ID of the Internet Gateway"
  value       = aws_internet_gateway.this.id
}

output "public_route_table_id" {
  description = "ID of the public route table"
  value       = aws_route_table.public.id
}

output "private_route_table_id" {
  description = "ID of the private route table"
  value       = aws_route_table.private.id
}

# -------------------------
# AZs & Subnets
# -------------------------
output "azs_used" {
  description = "Distinct list of Availability Zones used"
  value       = distinct([for s in local.public_subnets : s.az])
}

output "requested_subnet_pairs" {
  description = "Number of AZ pairs requested (1 public + 1 private per AZ)"
  value       = local.requested_subnet_pairs
}

output "total_subnets_needed" {
  description = "Total number of subnets required (public + private)"
  value       = local.total_subnets_needed
}

output "newbits_used" {
  description = "Final newbits used to derive subnet CIDRs"
  value       = local.final_newbits
}

output "subnets_per_az" {
  description = "Count of subnets (public + private) per AZ"
  value       = local.subnets_per_az
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = [for s in aws_subnet.public : s.id]
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = [for s in aws_subnet.private : s.id]
}

# -------------------------
# AMI & Instance
# -------------------------
output "resolved_ami_id" {
  description = "AMI ID resolved via SSM (preferred) or latest self-owned AMI (fallback)"
  value       = local.ami_id
  sensitive   = true
}

output "application_security_group_id" {
  description = "ID of the application security group"
  value       = aws_security_group.application.id
}

output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.webapp.id
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.webapp.public_ip
}

output "instance_private_ip" {
  description = "Private IP address of the EC2 instance"
  value       = aws_instance.webapp.private_ip
}

output "application_url" {
  description = "Health check URL for the deployed application"
  value       = "http://${aws_instance.webapp.public_ip}:${var.app_port}/healthz"
}

output "ssh_command" {
  value       = "ssh -i C:/Users/siddh/.ssh/csye6225-key ec2-user@${aws_instance.webapp.public_ip}"
  description = "Command to SSH into the instance"
}

output "rds_endpoint" {
  description = "RDS instance endpoint"
  value       = aws_db_instance.csye6225.endpoint
}

output "rds_address" {
  description = "RDS instance address"
  value       = aws_db_instance.csye6225.address
}

output "s3_bucket_name" {
  description = "S3 bucket name for images"
  value       = aws_s3_bucket.images.bucket
}

output "db_password" {
  description = "RDS database password"
  value       = random_password.db_password.result
  sensitive   = true
}

# ========================================
# ROUTE53 / DOMAIN OUTPUTS
# ========================================

output "route53_zone_id" {
  description = "Route53 hosted zone ID"
  value       = data.aws_route53_zone.selected.zone_id
}

output "route53_zone_name" {
  description = "Route53 hosted zone name"
  value       = data.aws_route53_zone.selected.name
}

output "route53_nameservers" {
  description = "Route53 nameservers - Configure these in Namecheap"
  value       = data.aws_route53_zone.selected.name_servers
}

output "webapp_fqdn" {
  description = "Application domain name"
  value       = aws_route53_record.webapp.fqdn
}

output "webapp_domain_url" {
  description = "Application health check URL via domain"
  value       = "http://${aws_route53_record.webapp.name}:${var.app_port}/healthz"
}