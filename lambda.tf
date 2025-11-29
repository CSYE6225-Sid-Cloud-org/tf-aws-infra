# ========================================
# DYNAMODB TABLE FOR EMAIL TRACKING
# ========================================

resource "aws_dynamodb_table" "email_tracking" {
  name         = "${var.name_prefix}-${random_id.suffix.hex}-email-tracking"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "token"

  attribute {
    name = "token"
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

  # This will be updated by GitHub Actions workflow
  filename         = "${path.module}/lambda-placeholder.zip"
  source_code_hash = filebase64sha256("${path.module}/lambda-placeholder.zip")

  environment {
    variables = {
      SENDGRID_SECRET_ARN = aws_secretsmanager_secret.sendgrid_api_key.arn
      FROM_EMAIL          = var.lambda_from_email
      DOMAIN_NAME         = var.subdomain != "" ? "${var.subdomain}.${var.domain_name}" : var.domain_name
      DYNAMODB_TABLE      = aws_dynamodb_table.email_tracking.name
      AWS_REGION_PARAM    = var.region
    }
  }

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-email-verification-lambda"
  }, var.tags)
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
# SNS SUBSCRIPTION TO LAMBDA
# ========================================

resource "aws_sns_topic_subscription" "lambda_subscription" {
  topic_arn = aws_sns_topic.user_verification.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.email_verification.arn

  depends_on = [aws_lambda_permission.allow_sns]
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