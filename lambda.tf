# ========================================
# LAMBDA EXECUTION ROLE
# ========================================

resource "aws_iam_role" "lambda_execution" {
  name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-role"
  }, var.tags)
}

# ========================================
# LAMBDA POLICY FOR CLOUDWATCH LOGS
# ========================================

resource "aws_iam_policy" "lambda_logging" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lambda-logging"
  description = "CloudWatch Logs permissions for Lambda"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ]
      Resource = "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/*"
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-logging-policy"
  }, var.tags)
}

# ========================================
# LAMBDA POLICY FOR SES
# ========================================

resource "aws_iam_policy" "lambda_ses" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lambda-ses"
  description = "SES permissions for Lambda to send emails"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ses:SendEmail",
        "ses:SendRawEmail"
      ]
      Resource = "*"
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-ses-policy"
  }, var.tags)
}

# ========================================
# LAMBDA POLICY FOR DYNAMODB (TRACKING)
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
        "dynamodb:Query"
      ]
      Resource = aws_dynamodb_table.email_tracking.arn
    }]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-dynamodb-policy"
  }, var.tags)
}
# ========================================
# LAMBDA POLICY FOR SECRETS MANAGER (EMAIL)
# ========================================

resource "aws_iam_policy" "lambda_secrets_email" {
  name        = "${var.name_prefix}-${random_id.suffix.hex}-lambda-secrets-email"
  description = "Secrets Manager permissions for email service credentials"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = aws_secretsmanager_secret.sendgrid_api_key.arn
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = aws_kms_key.secrets_email.arn
      }
    ]
  })

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-secrets-email-policy"
  }, var.tags)
}

resource "aws_iam_role_policy_attachment" "lambda_secrets_email_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_secrets_email.arn
}

# ========================================
# ATTACH POLICIES TO LAMBDA ROLE
# ========================================

resource "aws_iam_role_policy_attachment" "lambda_logging_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_logging.arn
}

resource "aws_iam_role_policy_attachment" "lambda_ses_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_ses.arn
}

resource "aws_iam_role_policy_attachment" "lambda_dynamodb_attach" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = aws_iam_policy.lambda_dynamodb.arn
}


# ========================================
# DYNAMODB TABLE FOR EMAIL TRACKING
# ========================================

resource "aws_dynamodb_table" "email_tracking" {
  name         = "${var.name_prefix}-${random_id.suffix.hex}-email-tracking"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "email"

  attribute {
    name = "email"
    type = "S"
  }

  ttl {
    attribute_name = "ttl"
    enabled        = true
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-email-tracking"
  }, var.tags)
}

# ========================================
# LAMBDA FUNCTION
# ========================================

resource "aws_lambda_function" "email_verification" {
  function_name = "${var.name_prefix}-${random_id.suffix.hex}-email-verification"
  role          = aws_iam_role.lambda_execution.arn
  handler       = "index.handler"
  runtime       = "nodejs20.x"
  timeout       = 30
  memory_size   = 256

  filename         = "${path.module}/lambda-placeholder.zip"
  source_code_hash = filebase64sha256("${path.module}/lambda-placeholder.zip")

  environment {
    variables = {
      FROM_EMAIL          = var.lambda_from_email
      DOMAIN_NAME         = var.subdomain != "" ? "${var.subdomain}.${var.domain_name}" : var.domain_name
      DYNAMODB_TABLE      = aws_dynamodb_table.email_tracking.name
      AWS_REGION_PARAM    = var.region
      SENDGRID_SECRET_ARN = aws_secretsmanager_secret.sendgrid_api_key.arn
    }
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-email-verification-lambda"
  }, var.tags)

  depends_on = [
    aws_iam_role_policy_attachment.lambda_logging_attach,
    aws_iam_role_policy_attachment.lambda_ses_attach,
    aws_iam_role_policy_attachment.lambda_dynamodb_attach
  ]
}

# ========================================
# LAMBDA PERMISSION FOR SNS
# ========================================

resource "aws_lambda_permission" "allow_sns" {
  statement_id  = "AllowExecutionFromSNS"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.email_verification.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.user_verification.arn
}

# ========================================
# CLOUDWATCH LOG GROUP FOR LAMBDA
# ========================================

resource "aws_cloudwatch_log_group" "lambda_logs" {
  name              = "/aws/lambda/${aws_lambda_function.email_verification.function_name}"
  retention_in_days = 7

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-lambda-logs"
  }, var.tags)
}