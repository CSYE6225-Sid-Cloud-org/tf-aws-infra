data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # Get all available AZs in the region
  available_azs      = data.aws_availability_zones.available.names
  available_az_count = length(local.available_azs)

  # Determine base AZs to use
  base_azs = length(var.az_names) > 0 ? var.az_names : local.available_azs

  # Calculate total subnets needed based on requested AZ count
  requested_subnet_pairs = var.az_count > 0 ? var.az_count : length(local.base_azs)
  total_subnets_needed   = local.requested_subnet_pairs * 2

  # Calculate minimum newbits needed to fit all subnets
  min_newbits = ceil(log(local.total_subnets_needed, 2))

  # Use the larger of user-provided or minimum required
  calculated_newbits = var.subnet_newbits > 0 ? max(var.subnet_newbits, local.min_newbits) : local.min_newbits

  # Calculate maximum subnets possible with the VPC CIDR
  vpc_prefix           = tonumber(regex("/([0-9]+)$", var.vpc_cidr)[0])
  max_possible_newbits = 28 - local.vpc_prefix

  # Final newbits: ensure it doesn't exceed AWS limits
  final_newbits = min(local.calculated_newbits, local.max_possible_newbits)

  # Create public subnet distribution
  public_subnets = {
    for i in range(local.requested_subnet_pairs) : i => {
      az         = local.base_azs[i % length(local.base_azs)]
      cidr_index = i * 2
      subnet_num = i
    }
  }

  # Create private subnet distribution
  private_subnets = {
    for i in range(local.requested_subnet_pairs) : i => {
      az         = local.base_azs[i % length(local.base_azs)]
      cidr_index = i * 2 + 1
      subnet_num = i
    }
  }

  # Count subnets per AZ for reporting
  subnets_per_az = {
    for az in local.base_azs : az => length([
      for subnet in concat(values(local.public_subnets), values(local.private_subnets)) : subnet
      if subnet.az == az
    ])
  }

  # AMI selection logic
  ami_to_use = var.ami_id != "" ? var.ami_id : data.aws_ami.webapp.id
}

resource "random_id" "suffix" {
  byte_length = 2
  keepers = {
    name_prefix = var.name_prefix
    vpc_cidr    = var.vpc_cidr
  }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = var.enable_dns_support
  enable_dns_hostnames = var.enable_dns_hostnames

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

# Public subnets - distributed across available AZs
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

# Private subnets - distributed across available AZs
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

# Public route table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-rtb-public"
  }, var.tags)
}

# Default route to Internet via IGW
resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.public_route_cidr
  gateway_id             = aws_internet_gateway.this.id
}

# Private route table
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-rtb-private"
  }, var.tags)
}

# Associate all public subnets
resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# Associate all private subnets
resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# Data source to find latest custom AMI
data "aws_ami" "webapp" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = [var.ami_name_filter]
  }

  filter {
    name   = "state"
    values = ["available"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

# Application Security Group
resource "aws_security_group" "application" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-app-sg"
  description = "Security group for web application EC2 instances"
  vpc_id      = aws_vpc.this.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH access"
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP access"
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS access"
  }

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Application port"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound"
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-app-sg"
  }, var.tags)
}

# EC2 Instance
resource "aws_instance" "webapp" {
  ami                    = local.ami_to_use
  instance_type          = var.instance_type
  subnet_id              = values(aws_subnet.public)[0].id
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
              cloud-init status --wait
              systemctl start webapp.service
              sleep 10
              systemctl status webapp.service || true
              EOF

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-webapp"
  }, var.tags)

  depends_on = [
    aws_internet_gateway.this,
    aws_route_table_association.public
  ]
}