# ========================================
# IAM ROLE FOR EC2 WITH CLOUDWATCH
# ========================================

resource "aws_iam_role" "ec2_cloudwatch_role" {
  name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-cloudwatch-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-cloudwatch-role"
  }, var.tags)
}

# ========================================
# S3 ACCESS POLICY
# ========================================

resource "aws_iam_policy" "s3_access" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-s3-policy"
  description = "Allow EC2 to access S3 bucket for images"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject",
        "s3:ListBucket"
      ]
      Resource = [
        aws_s3_bucket.images.arn,
        "${aws_s3_bucket.images.arn}/*"
      ]
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-s3-policy"
  }, var.tags)
}

# ========================================
# CLOUDWATCH AGENT POLICY
# ========================================

resource "aws_iam_policy" "cloudwatch_agent_policy" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-cloudwatch-policy"
  description = "Policy for CloudWatch Agent to send logs and metrics"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "cloudwatch:PutMetricData"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeVolumes",
          "ec2:DescribeTags",
          "ec2:DescribeInstances"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams",
          "logs:DescribeLogGroups"
        ]
        Resource = [
          "arn:aws:logs:${var.region}:*:log-group:/aws/ec2/csye6225:*",
          "arn:aws:logs:${var.region}:*:log-group:/aws/ec2/csye6225"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter",
          "ssm:PutParameter"
        ]
        Resource = "arn:aws:ssm:${var.region}:*:parameter/AmazonCloudWatch-*"
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-cloudwatch-policy"
  }, var.tags)
}

# ========================================
# ATTACH POLICIES TO ROLE
# ========================================

resource "aws_iam_role_policy_attachment" "ec2_s3_attach" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = aws_iam_policy.s3_access.arn
}

resource "aws_iam_role_policy_attachment" "ec2_cloudwatch_attach" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = aws_iam_policy.cloudwatch_agent_policy.arn
}

# ========================================
# INSTANCE PROFILE
# ========================================

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-profile"
  role = aws_iam_role.ec2_cloudwatch_role.name

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-profile"
  }, var.tags)
}