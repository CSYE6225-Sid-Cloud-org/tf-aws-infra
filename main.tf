# ---------- Data ----------
data "aws_availability_zones" "available" {
  state = "available"
}

# ---------- Locals ----------
locals {
  available_azs      = data.aws_availability_zones.available.names
  available_az_count = length(local.available_azs)

  base_azs = length(var.az_names) > 0 ? var.az_names : local.available_azs

  requested_subnet_pairs = var.az_count > 0 ? min(var.az_count, length(local.base_azs)) : length(local.base_azs)
  total_subnets_needed   = local.requested_subnet_pairs * 2

  # ceil(log2(n))
  min_newbits = ceil(log(local.total_subnets_needed, 2))

  vpc_prefix           = tonumber(split("/", var.vpc_cidr)[1])
  max_possible_newbits = 28 - local.vpc_prefix

  calculated_newbits = var.subnet_newbits > 0 ? max(var.subnet_newbits, local.min_newbits) : local.min_newbits
  final_newbits      = min(local.calculated_newbits, local.max_possible_newbits)

  public_subnets = {
    for i in range(local.requested_subnet_pairs) : i => {
      az         = local.base_azs[i % length(local.base_azs)]
      cidr_index = i * 2
      subnet_num = i
    }
  }

  private_subnets = {
    for i in range(local.requested_subnet_pairs) : i => {
      az         = local.base_azs[i % length(local.base_azs)]
      cidr_index = i * 2 + 1
      subnet_num = i
    }
  }

  subnets_per_az = {
    for az in local.base_azs : az => length([
      for s in concat(values(local.public_subnets), values(local.private_subnets)) : s
      if s.az == az
    ])
  }
}

# ---------- VPC ----------
resource "random_id" "suffix" {
  byte_length = 2
  keepers = {
    name_prefix = var.name_prefix
    vpc_cidr    = var.vpc_cidr
  }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-vpc"
  }, var.tags)
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-igw"
  }, var.tags)
}

# ---------- Subnets ----------
resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.value.az
  cidr_block              = cidrsubnet(var.vpc_cidr, local.final_newbits, each.value.cidr_index)
  map_public_ip_on_launch = var.map_public_ip_on_launch

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-public-${each.value.az}-${each.key}"
    Tier = var.public_tier_tag
    AZ   = each.value.az
    Type = "public"
  }, var.tags)
}

resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id            = aws_vpc.this.id
  availability_zone = each.value.az
  cidr_block        = cidrsubnet(var.vpc_cidr, local.final_newbits, each.value.cidr_index)

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-private-${each.value.az}-${each.key}"
    Tier = var.private_tier_tag
    AZ   = each.value.az
    Type = "private"
  }, var.tags)
}

# ---------- Routing ----------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-rtb-public"
  }, var.tags)
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.public_route_cidr
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-rtb-private"
  }, var.tags)
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# ---------- Security Group ----------
resource "aws_security_group" "application" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-app-sg"
  description = "Security group for web application EC2 instances"
  vpc_id      = aws_vpc.this.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH"
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP"
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS"
  }

  ingress {
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "App"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "All egress"
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-app-sg"
  }, var.tags)
}

# ---------- AMI (SSM → fallback) ----------
data "aws_ssm_parameter" "webapp_ami" {
  count = var.ssm_latest_ami_parameter_name != "" ? 1 : 0
  name  = var.ssm_latest_ami_parameter_name
}

data "aws_ami" "latest_webapp" {
  count       = var.ssm_latest_ami_parameter_name == "" ? 1 : 0
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["${var.ami_name_prefix}*"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

locals {
  ami_id = try(
    data.aws_ssm_parameter.webapp_ami[0].value,
    length(data.aws_ami.latest_webapp) > 0 ? data.aws_ami.latest_webapp[0].id : null
  )
}

# ---------- EC2 ----------
resource "aws_instance" "webapp" {
  ami           = local.ami_id
  instance_type = var.instance_type

  # Pick first public subnet in stable order
  subnet_id = sort([for s in aws_subnet.public : s.id])[0]

  vpc_security_group_ids = [aws_security_group.application.id]
  key_name               = var.key_name != "" ? var.key_name : null

  root_block_device {
    volume_size           = 25
    volume_type           = "gp2"
    delete_on_termination = true
  }

  disable_api_termination = false

  user_data = <<-EOF
              #!/bin/bash
              set -e
              systemctl start webapp.service || true
              EOF

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-webapp"
  }, var.tags)

  depends_on = [
    aws_internet_gateway.this,
    aws_route_table_association.public
  ]
}
