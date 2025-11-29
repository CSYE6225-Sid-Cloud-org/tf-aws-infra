# ========================================
# SNS TOPIC FOR EMAIL VERIFICATION
# ========================================

resource "aws_sns_topic" "user_verification" {
  name              = "${var.name_prefix}-${random_id.suffix.hex}-user-verification"
  display_name      = "User Email Verification Topic"
  kms_master_key_id = aws_kms_key.sns.id

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-user-verification-topic"
  }, var.tags)
}

# ========================================
# SNS TOPIC POLICY
# ========================================

resource "aws_sns_topic_policy" "user_verification_policy" {
  arn = aws_sns_topic.user_verification.arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEC2Publish"
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.ec2_cloudwatch_role.arn
        }
        Action = [
          "SNS:Publish"
        ]
        Resource = aws_sns_topic.user_verification.arn
      }
    ]
  })
}

# NOTE: aws_sns_topic_subscription is in lambda.tf, not here!