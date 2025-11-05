# VPC
output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

# Subnets
output "public_subnet_ids" {
  value = [for s in aws_subnet.public : s.id]
}

output "private_subnet_ids" {
  value = [for s in aws_subnet.private : s.id]
}

# EC2
output "instance_id" {
  value = aws_instance.webapp.id
}

output "instance_public_ip" {
  value = aws_instance.webapp.public_ip
}

output "ami_id" {
  value     = local.ami_id
  sensitive = true
}

# RDS
output "rds_endpoint" {
  value = aws_db_instance.csye6225.endpoint
}

output "rds_address" {
  value = aws_db_instance.csye6225.address
}

output "db_password" {
  value     = random_password.db_password.result
  sensitive = true
}

# S3
output "s3_bucket_name" {
  value = aws_s3_bucket.images.bucket
}

# Route53 - Made optional/safe
output "route53_zone_id" {
  value       = try(data.aws_route53_zone.selected.zone_id, "not-configured")
  description = "Route53 hosted zone ID"
}

output "webapp_fqdn" {
  value       = try(aws_route53_record.webapp.fqdn, "not-configured")
  description = "Fully qualified domain name for webapp"
}

output "webapp_domain_url" {
  value       = try("http://${aws_route53_record.webapp.name}:${var.app_port}/healthz", "not-configured")
  description = "Health check URL using domain name"
}

# CloudWatch
output "cloudwatch_log_group" {
  value = aws_cloudwatch_log_group.webapp_logs.name
}

# Summary
output "deployment_summary" {
  value = <<-EOT
  
  ========================================
  DEPLOYMENT COMPLETE
  ========================================
  
  URL (IP):     http://${aws_instance.webapp.public_ip}:${var.app_port}/healthz
  URL (Domain): ${try("http://${aws_route53_record.webapp.name}:${var.app_port}/healthz", "Route53 not configured")}
  
  Database:     ${aws_db_instance.csye6225.endpoint}
  S3 Bucket:    ${aws_s3_bucket.images.bucket}
  
  CloudWatch:   /aws/ec2/csye6225
  Metrics:      CSYE6225/WebApp
  
  ========================================
  COMMANDS
  ========================================
  
  # View logs
  aws logs tail /aws/ec2/csye6225 --follow --profile ${var.aws_profile}
  
  # List metrics
  aws cloudwatch list-metrics --namespace CSYE6225/WebApp --profile ${var.aws_profile}
  
  # Get DB password
  terraform output -raw db_password
  
  ========================================
  EOT
}