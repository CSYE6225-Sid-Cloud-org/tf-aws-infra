data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # All available AZs in region
  available_azs      = data.aws_availability_zones.available.names
  available_az_count = length(local.available_azs)

  # Use explicit list if provided; otherwise all available
  base_azs = length(var.az_names) > 0 ? var.az_names : local.available_azs

  # Number of AZ pairs requested, capped by what exists
  requested_subnet_pairs = var.az_count > 0 ? min(var.az_count, length(local.base_azs)) : length(local.base_azs)

  # Total subnets required (public+private per AZ)
  total_subnets_needed = local.requested_subnet_pairs * 2

  # Minimum newbits to fit that many subnets (ceil(log2(n)))
  min_newbits = ceil(log(local.total_subnets_needed) / log(2))

  # Max newbits allowed so that resulting subnet prefixes are <= /28
  vpc_prefix           = tonumber(element(split(var.vpc_cidr, "/"), 1))
  max_possible_newbits = 28 - local.vpc_prefix

  # Use user hint (var.subnet_newbits) but ensure enough blocks and cap by AWS limit
  calculated_newbits = var.subnet_newbits > 0 ? max(var.subnet_newbits, local.min_newbits) : local.min_newbits
  final_newbits      = min(local.calculated_newbits, local.max_possible_newbits)

  # Distribute public/private subnets across AZs (even indices public, odd private)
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
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge({ Name = "${var.name_prefix}-${random_id.suffix.hex}-vpc" }, var.tags)
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge({ Name = "${var.name_prefix}-${random_id.suffix.hex}-igw" }, var.tags)
}

# -------- Subnets: 1 public + 1 private per AZ --------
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

# -------- Route tables + associations --------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = merge({ Name = "${var.name_prefix}-${random_id.suffix.hex}-rtb-public" }, var.tags)
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = var.public_route_cidr
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  tags   = merge({ Name = "${var.name_prefix}-${random_id.suffix.hex}-rtb-private" }, var.tags)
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

# -------- Security Group (no DB port) --------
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

  tags = merge({ Name = "${var.name_prefix}-${random_id.suffix.hex}-app-sg" }, var.tags)
}


# -------- A5: AMI resolution (SSM → fallback by name) --------
data "aws_ssm_parameter" "webapp_ami" {
  name = var.ssm_latest_ami_parameter_name
}

data "aws_ami" "latest_webapp" {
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
  ami_id = try(data.aws_ssm_parameter.webapp_ami.value, data.aws_ami.latest_webapp.id)
}

# -------- EC2 Instance --------
resource "aws_instance" "webapp" {
  ami                    = local.ami_id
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

  # Optional: kick systemd service (image already has it enabled)
  user_data = <<-EOF
              #!/bin/bash
              set -e
              systemctl start webapp.service || true
              EOF

  tags = merge({ Name = "${var.name_prefix}-${random_id.suffix.hex}-webapp" }, var.tags)

  depends_on = [
    aws_internet_gateway.this,
    aws_route_table_association.public
  ]
}
