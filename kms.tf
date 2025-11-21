# ========================================
# KMS KEY FOR EC2 VOLUMES
# ========================================

resource "aws_kms_key" "ec2" {
  description             = "KMS key for EC2 EBS volume encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ec2-kms"
  }, var.tags)
}

resource "aws_kms_alias" "ec2" {
  name          = "alias/${var.name_prefix}-${random_id.suffix.hex}-ec2-encryption"
  target_key_id = aws_kms_key.ec2.key_id
}

# ========================================
# KMS KEY FOR RDS
# ========================================

resource "aws_kms_key" "rds" {
  description             = "KMS key for RDS encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-rds-kms"
  }, var.tags)
}

resource "aws_kms_alias" "rds" {
  name          = "alias/${var.name_prefix}-${random_id.suffix.hex}-rds-encryption"
  target_key_id = aws_kms_key.rds.key_id
}

# ========================================
# KMS KEY FOR S3
# ========================================

resource "aws_kms_key" "s3" {
  description             = "KMS key for S3 bucket encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-s3-kms"
  }, var.tags)
}

resource "aws_kms_alias" "s3" {
  name          = "alias/${var.name_prefix}-${random_id.suffix.hex}-s3-encryption"
  target_key_id = aws_kms_key.s3.key_id
}

# ========================================
# KMS KEY FOR SECRETS MANAGER (DATABASE)
# ========================================

resource "aws_kms_key" "secrets_db" {
  description             = "KMS key for database password in Secrets Manager"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow EC2 to decrypt"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.ec2_cloudwatch_role.arn
        }
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = "*"
      },
      {
        Sid    = "Allow Secrets Manager"
        Effect = "Allow"
        Principal = {
          Service = "secretsmanager.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-secrets-db-kms"
  }, var.tags)
}

resource "aws_kms_alias" "secrets_db" {
  name          = "alias/${var.name_prefix}-${random_id.suffix.hex}-secrets-db"
  target_key_id = aws_kms_key.secrets_db.key_id
}

# ========================================
# KMS KEY FOR SNS
# ========================================

resource "aws_kms_key" "sns" {
  description             = "KMS key for SNS topic encryption"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow SNS to use the key"
        Effect = "Allow"
        Principal = {
          Service = "sns.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      },
      {
        Sid    = "Allow EC2 role to publish"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.ec2_cloudwatch_role.arn
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-sns-kms"
  }, var.tags)
}

resource "aws_kms_alias" "sns" {
  name          = "alias/${var.name_prefix}-${random_id.suffix.hex}-sns-encryption"
  target_key_id = aws_kms_key.sns.key_id
}

# ========================================
# DATA SOURCE FOR CURRENT ACCOUNT
# ========================================

data "aws_caller_identity" "current" {}
# ========================================
# KMS KEY FOR SECRETS MANAGER (EMAIL SERVICE)
# ========================================

resource "aws_kms_key" "secrets_email" {
  description             = "KMS key for email service credentials in Secrets Manager"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow Lambda to decrypt"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.lambda_execution.arn
        }
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = "*"
      },
      {
        Sid    = "Allow Secrets Manager"
        Effect = "Allow"
        Principal = {
          Service = "secretsmanager.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-secrets-email-kms"
  }, var.tags)
}

resource "aws_kms_alias" "secrets_email" {
  name          = "alias/${var.name_prefix}-${random_id.suffix.hex}-secrets-email"
  target_key_id = aws_kms_key.secrets_email.key_id
}