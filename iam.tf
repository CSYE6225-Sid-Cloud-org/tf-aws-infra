# ========================================
# IAM ROLE FOR EC2
# ========================================

resource "aws_iam_role" "ec2_cloudwatch_role" {
  name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-role"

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
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-role"
  }, var.tags)
}

# ========================================
# S3 ACCESS POLICY
# ========================================

resource "aws_iam_policy" "s3_access" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-s3-policy"
  description = "S3 access for image storage"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject", "s3:ListBucket"]
        Resource = [
          aws_s3_bucket.images.arn,
          "${aws_s3_bucket.images.arn}/*"
        ]
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.s3.arn
      }
    ]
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
  description = "CloudWatch agent permissions"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["cloudwatch:PutMetricData"]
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
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:PutParameter"]
        Resource = "arn:aws:ssm:${var.region}:*:parameter/AmazonCloudWatch-*"
      },
      {
        Effect = "Allow"
        Action = ["kms:Decrypt", "kms:DescribeKey", "kms:GenerateDataKey"]
        Resource = [
          aws_kms_key.ec2.arn,
          aws_kms_key.s3.arn
        ]
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-cloudwatch-policy"
  }, var.tags)
}

# ========================================
# SNS PUBLISH POLICY FOR EC2
# ========================================

resource "aws_iam_policy" "sns_publish" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-sns-publish-policy"
  description = "Allow EC2 to publish to SNS topic"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["sns:Publish"]
        Resource = aws_sns_topic.user_verification.arn
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:GenerateDataKey"]
        Resource = aws_kms_key.sns.arn
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-sns-publish-policy"
  }, var.tags)
}

# ========================================
# SECRETS MANAGER READ POLICY FOR EC2
# ========================================

resource "aws_iam_policy" "secrets_manager_read" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-secrets-read-policy"
  description = "Allow EC2 to read database password from Secrets Manager"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
        Resource = aws_secretsmanager_secret.db_password.arn
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:DescribeKey"]
        Resource = aws_kms_key.secrets_db.arn
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-secrets-read-policy"
  }, var.tags)
}

# ========================================
# ATTACH POLICIES TO EC2 ROLE
# ========================================

resource "aws_iam_role_policy_attachment" "ec2_s3_attach" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = aws_iam_policy.s3_access.arn
}

resource "aws_iam_role_policy_attachment" "ec2_cloudwatch_attach" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = aws_iam_policy.cloudwatch_agent_policy.arn
}

resource "aws_iam_role_policy_attachment" "ec2_sns_attach" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = aws_iam_policy.sns_publish.arn
}

resource "aws_iam_role_policy_attachment" "ec2_secrets_attach" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = aws_iam_policy.secrets_manager_read.arn
}

# ========================================
# SSM FOR EC2 (REQUIRED)
# ========================================

resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# ========================================
# EC2 INSTANCE PROFILE
# ========================================

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-profile"
  role = aws_iam_role.ec2_cloudwatch_role.name

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-profile"
  }, var.tags)
}

# ========================================
# LAMBDA EXECUTION ROLE
# ========================================

resource "aws_iam_role" "lambda_execution" {
  name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-role"
  }, var.tags)
}

# ========================================
# LAMBDA CLOUDWATCH LOGGING POLICY
# ========================================

resource "aws_iam_policy" "lambda_logging" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lambda-logging"
  description = "CloudWatch Logs permissions for Lambda"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "arn:aws:logs:${var.region}:*:log-group:/aws/lambda/*"
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-logging-policy"
  }, var.tags)
}

# ========================================
# LAMBDA SENDGRID SECRET ACCESS POLICY
# ========================================

resource "aws_iam_policy" "lambda_sendgrid_secret" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lambda-sendgrid-secret"
  description = "Allow Lambda to read SendGrid API key from Secrets Manager"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
        Resource = aws_secretsmanager_secret.sendgrid_api_key.arn
      },
      {
        Effect   = "Allow"
        Action   = ["kms:Decrypt", "kms:DescribeKey"]
        Resource = aws_kms_key.secrets_email.arn
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-sendgrid-policy"
  }, var.tags)
}

# ========================================
# LAMBDA DYNAMODB ACCESS POLICY
# ========================================

resource "aws_iam_policy" "lambda_dynamodb" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lambda-dynamodb"
  description = "DynamoDB permissions for tracking sent emails"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "dynamodb:PutItem",
        "dynamodb:GetItem",
        "dynamodb:UpdateItem"
      ]
      Resource = aws_dynamodb_table.email_tracking.arn
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-dynamodb-policy"
  }, var.tags)
}

# ========================================
# ATTACH POLICIES TO LAMBDA ROLE
# ========================================

resource "aws_iam_role_policy_attachment" "lambda_logging_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_logging.arn
}

resource "aws_iam_role_policy_attachment" "lambda_sendgrid_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_sendgrid_secret.arn
}

resource "aws_iam_role_policy_attachment" "lambda_dynamodb_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_dynamodb.arn
}