data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # Choose AZs: prefer explicit var.az_names, else first az_count available
  azs = length(var.az_names) > 0
    ? var.az_names
    : slice(data.aws_availability_zones.available.names, 0, var.az_count)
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

# Public subnets (index * 2)
resource "aws_subnet" "public" {
  for_each = toset(local.azs)

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.value
  cidr_block              = cidrsubnet(var.vpc_cidr, var.subnet_newbits, index(local.azs, each.value) * 2)
  map_public_ip_on_launch = var.map_public_ip_on_launch

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-public-${each.value}"
    Tier = var.public_tier_tag
  }, var.tags)
}

# Private subnets (index * 2 + 1)
resource "aws_subnet" "private" {
  for_each = toset(local.azs)

  vpc_id            = aws_vpc.this.id
  availability_zone = each.value
  cidr_block        = cidrsubnet(var.vpc_cidr, var.subnet_newbits, index(local.azs, each.value) * 2 + 1)

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-private-${each.value}"
    Tier = var.private_tier_tag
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
