# ========================================
# LOAD BALANCER SECURITY GROUP
# ========================================

resource "aws_security_group" "load_balancer" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lb-sg"
  description = "Security group for Application Load Balancer"
  vpc_id      = aws_vpc.this.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP from Internet"
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS from Internet"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All egress traffic"
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lb-sg"
  }, var.tags)
}

# ========================================
# APPLICATION SECURITY GROUP (UPDATED)
# ========================================

resource "aws_security_group" "application" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-app-sg"
  description = "Security group for web application EC2 instances"
  vpc_id      = aws_vpc.this.id

  # SSH access (for debugging - can be removed in production)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH for management"
  }

  # CRITICAL: Application port ONLY from Load Balancer
  ingress {
    from_port       = var.app_port
    to_port         = var.app_port
    protocol        = "tcp"
    security_groups = [aws_security_group.load_balancer.id]
    description     = "App port from Load Balancer ONLY"
  }

  # All outbound traffic (for RDS, S3, CloudWatch, etc.)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All egress traffic"
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-app-sg"
  }, var.tags)

  lifecycle {
    create_before_destroy = true
  }
}

# ========================================
# DATABASE SECURITY GROUP
# ========================================

resource "aws_security_group" "database" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-db-sg"
  description = "Security group for RDS PostgreSQL"
  vpc_id      = aws_vpc.this.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.application.id]
    description     = "PostgreSQL from application instances"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All egress traffic"
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-db-sg"
  }, var.tags)

  lifecycle {
    create_before_destroy = true
  }
}