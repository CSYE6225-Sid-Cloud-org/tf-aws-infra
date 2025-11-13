# ========================================
# LAUNCH TEMPLATE
# ========================================

resource "aws_launch_template" "webapp" {
  name_prefix   = "${var.name_prefix}-"
  image_id      = local.ami_id
  instance_type = var.instance_type
  key_name      = var.key_name != "" ? var.key_name : null

  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_profile.name
  }

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.application.id]
    delete_on_termination       = true
  }

  block_device_mappings {
    device_name = "/dev/sda1"

    ebs {
      volume_size           = 25
      volume_type           = "gp2"
      delete_on_termination = true
      encrypted             = true
      kms_key_id            = aws_kms_key.ec2.arn
    }
  }

  user_data = base64encode(templatefile("${path.module}/user-data.sh", {
    db_username   = var.db_username
    db_password   = random_password.db_password.result
    db_host       = aws_db_instance.csye6225.address
    db_port       = aws_db_instance.csye6225.port
    db_name       = var.db_name
    app_port      = var.app_port
    s3_bucket     = aws_s3_bucket.images.bucket
    aws_region    = var.region
    sns_topic_arn = aws_sns_topic.user_verification.arn
    secret_arn    = aws_secretsmanager_secret.db_password.arn
  }))

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
    instance_metadata_tags      = "disabled"
  }

  tag_specifications {
    resource_type = "instance"
    tags = merge({
      Name = "${var.name_prefix}-${random_id.suffix.hex}-asg-instance"
    }, var.tags)
  }

  tag_specifications {
    resource_type = "volume"
    tags = merge({
      Name = "${var.name_prefix}-${random_id.suffix.hex}-asg-volume"
    }, var.tags)
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-launch-template"
  }, var.tags)
}

# ========================================
# AUTO SCALING GROUP
# ========================================

resource "aws_autoscaling_group" "webapp" {
  name                = "${var.name_prefix}-${random_id.suffix.hex}-asg"
  vpc_zone_identifier = [for s in aws_subnet.public : s.id]

  min_size         = var.asg_min_size
  max_size         = var.asg_max_size
  desired_capacity = var.asg_desired_capacity

  default_cooldown          = var.asg_cooldown
  health_check_type         = "ELB"
  health_check_grace_period = var.asg_health_check_grace_period

  target_group_arns = [aws_lb_target_group.webapp.arn]

  launch_template {
    id      = aws_launch_template.webapp.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.name_prefix}-${random_id.suffix.hex}-asg-instance"
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }

  depends_on = [
    aws_lb.webapp,
    aws_lb_target_group.webapp,
    aws_db_instance.csye6225
  ]
}

# ========================================
# SCALE UP POLICY
# ========================================

resource "aws_autoscaling_policy" "scale_up" {
  name                   = "${var.name_prefix}-${random_id.suffix.hex}-scale-up"
  autoscaling_group_name = aws_autoscaling_group.webapp.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = 1
  cooldown               = var.asg_cooldown
  policy_type            = "SimpleScaling"
}

resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.name_prefix}-${random_id.suffix.hex}-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "60"
  statistic           = "Average"
  threshold           = var.scale_up_cpu_threshold

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.webapp.name
  }

  alarm_description = "Scale up when CPU > ${var.scale_up_cpu_threshold}%"
  alarm_actions     = [aws_autoscaling_policy.scale_up.arn]

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-cpu-high-alarm"
  }, var.tags)
}

# ========================================
# SCALE DOWN POLICY
# ========================================

resource "aws_autoscaling_policy" "scale_down" {
  name                   = "${var.name_prefix}-${random_id.suffix.hex}-scale-down"
  autoscaling_group_name = aws_autoscaling_group.webapp.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = -1
  cooldown               = var.asg_cooldown
  policy_type            = "SimpleScaling"
}

resource "aws_cloudwatch_metric_alarm" "cpu_low" {
  alarm_name          = "${var.name_prefix}-${random_id.suffix.hex}-cpu-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "60"
  statistic           = "Average"
  threshold           = var.scale_down_cpu_threshold

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.webapp.name
  }

  alarm_description = "Scale down when CPU < ${var.scale_down_cpu_threshold}%"
  alarm_actions     = [aws_autoscaling_policy.scale_down.arn]

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-cpu-low-alarm"
  }, var.tags)
}