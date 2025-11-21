# ========================================
# APPLICATION LOAD BALANCER
# ========================================

resource "aws_lb" "webapp" {
  name               = "${var.name_prefix}-${random_id.suffix.hex}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.load_balancer.id]
  subnets            = [for s in aws_subnet.public : s.id]

  enable_deletion_protection       = false
  enable_http2                     = true
  enable_cross_zone_load_balancing = true

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-alb"
  }, var.tags)
}

# ========================================
# TARGET GROUP
# ========================================

resource "aws_lb_target_group" "webapp" {
  name     = "${var.name_prefix}-${random_id.suffix.hex}-tg"
  port     = var.app_port
  protocol = "HTTP"
  vpc_id   = aws_vpc.this.id

  target_type = "instance"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 5
    interval            = 30
    path                = "/healthz"
    protocol            = "HTTP"
    matcher             = "200"
  }

  deregistration_delay = 60

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-tg"
  }, var.tags)
}

# ========================================
# LISTENER (HTTP Port 80)
# ========================================

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.webapp.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.webapp.arn
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-listener"
  }, var.tags)
}

# ========================================
# LISTENER (HTTPS Port 443)
# ONLY CREATED IF enable_https = true
# ========================================

resource "aws_lb_listener" "https" {
  count = var.subdomain != "" && var.enable_https ? 1 : 0

  load_balancer_arn = aws_lb.webapp.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2016-08"

  certificate_arn = var.subdomain == "dev" ? aws_acm_certificate_validation.webapp[0].certificate_arn : data.aws_acm_certificate.imported[0].arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.webapp.arn
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-https-listener"
  }, var.tags)
}