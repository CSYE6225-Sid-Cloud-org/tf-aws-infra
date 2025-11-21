# ========================================
# SECRETS MANAGER - DATABASE PASSWORD
# ========================================

resource "aws_secretsmanager_secret" "db_password" {
  name                    = "${var.name_prefix}-${random_id.suffix.hex}-db-password"
  description             = "RDS database password for webapp"
  kms_key_id              = aws_kms_key.secrets_db.arn
  recovery_window_in_days = 7

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-db-password"
  }, var.tags)
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id = aws_secretsmanager_secret.db_password.id

  secret_string = jsonencode({
    username = var.db_username
    password = random_password.db_password.result
    engine   = "postgres"
    host     = aws_db_instance.csye6225.address
    port     = aws_db_instance.csye6225.port
    dbname   = var.db_name
  })
}

# ========================================
# SECRETS MANAGER - SENDGRID API KEY
# ========================================

resource "aws_secretsmanager_secret" "sendgrid_api_key" {
  name                    = "${var.name_prefix}-${random_id.suffix.hex}-sendgrid-api-key"
  description             = "SendGrid API key for email verification"
  kms_key_id              = aws_kms_key.secrets_email.arn
  recovery_window_in_days = 7

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-sendgrid-api-key"
  }, var.tags)
}

resource "aws_secretsmanager_secret_version" "sendgrid_api_key" {
  secret_id = aws_secretsmanager_secret.sendgrid_api_key.id

  secret_string = jsonencode({
    api_key = var.sendgrid_api_key
  })
}