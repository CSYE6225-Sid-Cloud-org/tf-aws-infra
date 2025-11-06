# ========================================
# VPC OUTPUTS
# ========================================

output "vpc_id" {
  value       = aws_vpc.this.id
  description = "VPC ID"
}

output "vpc_cidr" {
  value       = aws_vpc.this.cidr_block
  description = "VPC CIDR block"
}

# ========================================
# SUBNET OUTPUTS
# ========================================

output "public_subnet_ids" {
  value       = [for s in aws_subnet.public : s.id]
  description = "List of public subnet IDs"
}

output "private_subnet_ids" {
  value       = [for s in aws_subnet.private : s.id]
  description = "List of private subnet IDs"
}

# ========================================
# LOAD BALANCER OUTPUTS
# ========================================

output "load_balancer_arn" {
  value       = aws_lb.webapp.arn
  description = "Application Load Balancer ARN"
}

output "load_balancer_dns_name" {
  value       = aws_lb.webapp.dns_name
  description = "Application Load Balancer DNS name"
}

output "load_balancer_zone_id" {
  value       = aws_lb.webapp.zone_id
  description = "Load Balancer Route53 Zone ID"
}

output "target_group_arn" {
  value       = aws_lb_target_group.webapp.arn
  description = "Target Group ARN"
}

# ========================================
# AUTO SCALING OUTPUTS
# ========================================

output "autoscaling_group_name" {
  value       = aws_autoscaling_group.webapp.name
  description = "Auto Scaling Group name"
}

output "launch_template_id" {
  value       = aws_launch_template.webapp.id
  description = "Launch Template ID"
}

output "launch_template_latest_version" {
  value       = aws_launch_template.webapp.latest_version
  description = "Latest version of Launch Template"
}

# ========================================
# AMI OUTPUT
# ========================================

output "ami_id" {
  value       = local.ami_id
  sensitive   = true
  description = "AMI ID used for instances"
}

# ========================================
# RDS OUTPUTS
# ========================================

output "rds_endpoint" {
  value       = aws_db_instance.csye6225.endpoint
  description = "RDS endpoint with port"
}

output "rds_address" {
  value       = aws_db_instance.csye6225.address
  description = "RDS hostname"
}

output "db_password" {
  value       = random_password.db_password.result
  sensitive   = true
  description = "RDS database password"
}

# ========================================
# S3 OUTPUTS
# ========================================

output "s3_bucket_name" {
  value       = aws_s3_bucket.images.bucket
  description = "S3 bucket name for images"
}

# ========================================
# ROUTE53 OUTPUTS
# ========================================

output "route53_zone_id" {
  value       = data.aws_route53_zone.subdomain.zone_id
  description = "Route53 hosted zone ID"
}

output "webapp_fqdn" {
  value       = aws_route53_record.webapp.fqdn
  description = "Fully qualified domain name for webapp"
}

output "webapp_domain_url" {
  value       = "http://${aws_route53_record.webapp.name}/healthz"
  description = "Health check URL using domain name"
}

output "load_balancer_url" {
  value       = "http://${aws_lb.webapp.dns_name}/healthz"
  description = "Health check URL using ALB DNS"
}

# ========================================
# CLOUDWATCH OUTPUTS
# ========================================

output "cloudwatch_log_group" {
  value       = aws_cloudwatch_log_group.webapp_logs.name
  description = "CloudWatch log group name"
}

# ========================================
# DEPLOYMENT SUMMARY
# ========================================

output "deployment_summary" {
  value = <<-EOT
  
  ========================================
  ASSIGNMENT 8 - DEPLOYMENT COMPLETE
  ========================================
  
  APPLICATION URLs:
  -----------------
  Domain:           http://${aws_route53_record.webapp.name}/healthz
  Load Balancer:    http://${aws_lb.webapp.dns_name}/healthz
  
  INFRASTRUCTURE:
  ---------------
  VPC:              ${aws_vpc.this.id} (${aws_vpc.this.cidr_block})
  Load Balancer:    ${aws_lb.webapp.arn}
  Target Group:     ${aws_lb_target_group.webapp.name}
  Auto Scaling:     ${aws_autoscaling_group.webapp.name}
                    Min: ${var.asg_min_size}, Max: ${var.asg_max_size}, Desired: ${var.asg_desired_capacity}
  
  DATABASE:
  ---------
  RDS Endpoint:     ${aws_db_instance.csye6225.endpoint}
  Database Name:    ${var.db_name}
  
  STORAGE:
  --------
  S3 Bucket:        ${aws_s3_bucket.images.bucket}
  
  MONITORING:
  -----------
  CloudWatch Logs:  /aws/ec2/csye6225
  Metrics:          CSYE6225/WebApp
  
  ========================================
  USEFUL COMMANDS
  ========================================
  
  # View logs
  aws logs tail /aws/ec2/csye6225 --follow --profile ${var.aws_profile}
  
  # Check target health
  aws elbv2 describe-target-health \
    --target-group-arn ${aws_lb_target_group.webapp.arn} \
    --profile ${var.aws_profile}
  
  # List ASG instances
  aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names ${aws_autoscaling_group.webapp.name} \
    --profile ${var.aws_profile}
  
  # Get DB password
  terraform output -raw db_password
  
  # Test application
  curl http://${aws_route53_record.webapp.name}/healthz
  curl http://${aws_lb.webapp.dns_name}/healthz
  
  ========================================
  EOT

  description = "Complete deployment summary with URLs and commands"
}