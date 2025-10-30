# ========================================
# CLOUDWATCH LOG GROUP
# ========================================

resource "aws_cloudwatch_log_group" "webapp_logs" {
  name              = "/aws/ec2/csye6225"
  retention_in_days = 7

  tags = merge({
    Name = "${var.name_prefix}-webapp-logs"
  }, var.tags)
}

# ========================================
# CLOUDWATCH LOG STREAM (Optional - can be created by agent)
# ========================================

# Note: Log streams are typically created automatically by CloudWatch agent
# based on instance ID, but you can pre-create them if needed