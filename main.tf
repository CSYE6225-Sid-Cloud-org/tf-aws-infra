# ========================================
# DATA SOURCES
# ========================================

data "aws_availability_zones" "available" {
  state = "available"
}

# ========================================
# LOCALS
# ========================================

locals {
  available_azs      = data.aws_availability_zones.available.names
  available_az_count = length(local.available_azs)

  base_azs = length(var.az_names) > 0 ? var.az_names : local.available_azs

  requested_subnet_pairs = var.az_count > 0 ? min(var.az_count, length(local.base_azs)) : length(local.base_azs)
  total_subnets_needed   = local.requested_subnet_pairs * 2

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

# ========================================
# RANDOM SUFFIX FOR UNIQUE NAMING
# ========================================

resource "random_id" "suffix" {
  byte_length = 2
  keepers = {
    name_prefix = var.name_prefix
    vpc_cidr    = var.vpc_cidr
  }
}

# ========================================
# VPC
# ========================================

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-vpc"
  }, var.tags)
}

# ========================================
# INTERNET GATEWAY
# ========================================

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-igw"
  }, var.tags)
}

# ========================================
# PUBLIC SUBNETS
# ========================================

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

# ========================================
# PRIVATE SUBNETS
# ========================================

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

# ========================================
# ROUTE TABLES
# ========================================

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

# ========================================
# ROUTE TABLE ASSOCIATIONS
# ========================================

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

# ========================================
# S3 BUCKET
# ========================================

resource "random_uuid" "s3_bucket" {
  keepers = {
    name_prefix = var.name_prefix
  }
}

resource "aws_s3_bucket" "images" {
  bucket        = random_uuid.s3_bucket.result
  force_destroy = true

  tags = merge({
    Name = "${var.name_prefix}-images-bucket"
  }, var.tags)
}

resource "aws_s3_bucket_public_access_block" "images" {
  bucket = aws_s3_bucket.images.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# REPLACE the existing aws_s3_bucket_server_side_encryption_configuration with:

resource "aws_s3_bucket_server_side_encryption_configuration" "images" {
  bucket = aws_s3_bucket.images.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.s3.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "images" {
  bucket = aws_s3_bucket.images.id

  rule {
    id     = "transition-to-ia"
    status = "Enabled"

    filter {}

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
  }
}

# ========================================
# RDS SUBNET GROUP
# ========================================

resource "aws_db_subnet_group" "this" {
  name       = "${var.name_prefix}-${random_id.suffix.hex}-db-subnet-group"
  subnet_ids = [for s in aws_subnet.private : s.id]

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-db-subnet-group"
  }, var.tags)
}

# ========================================
# RDS PARAMETER GROUP
# ========================================

resource "aws_db_parameter_group" "postgres" {
  name   = "${var.name_prefix}-${random_id.suffix.hex}-postgres16"
  family = "postgres16"

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-postgres-params"
  }, var.tags)
}

# ========================================
# RDS PASSWORD
# ========================================

resource "random_password" "db_password" {
  length           = 16
  special          = true
  override_special = "!$%*()-_=+[]<>:?"
}

# ========================================
# RDS INSTANCE
# ========================================

# REPLACE the existing aws_db_instance.csye6225 with this:

resource "aws_db_instance" "csye6225" {
  identifier     = "csye6225"
  engine         = "postgres"
  engine_version = "16.6"
  instance_class = "db.t3.micro"

  allocated_storage = 20
  storage_type      = "gp2"
  storage_encrypted = true
  kms_key_id        = aws_kms_key.rds.arn # ADD THIS LINE

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db_password.result

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.database.id]
  parameter_group_name   = aws_db_parameter_group.postgres.name

  publicly_accessible = false
  skip_final_snapshot = true
  multi_az            = false

  tags = merge({
    Name = "csye6225-rds"
  }, var.tags)
}

# ========================================
# AMI LOOKUP (SSM → Fallback)
# ========================================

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