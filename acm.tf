# ========================================
# ACM CERTIFICATE (DEV ENVIRONMENT ONLY)
# ========================================

resource "aws_acm_certificate" "webapp" {
  count = var.subdomain == "dev" ? 1 : 0

  domain_name       = "${var.subdomain}.${var.domain_name}"
  validation_method = "DNS"

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ssl-certificate"
  }, var.tags)

  lifecycle {
    create_before_destroy = true
  }
}

# ========================================
# ROUTE53 VALIDATION RECORDS (DEV ONLY)
# ========================================

resource "aws_route53_record" "cert_validation" {
  for_each = var.subdomain == "dev" ? {
    for dvo in aws_acm_certificate.webapp[0].domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  } : {}

  zone_id = data.aws_route53_zone.subdomain.zone_id
  name    = each.value.name
  type    = each.value.type
  records = [each.value.record]
  ttl     = 60

  allow_overwrite = true
}

# ========================================
# CERTIFICATE VALIDATION (DEV ONLY)
# ========================================

resource "aws_acm_certificate_validation" "webapp" {
  count = var.subdomain == "dev" ? 1 : 0

  certificate_arn         = aws_acm_certificate.webapp[0].arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# ========================================
# DATA SOURCE FOR IMPORTED CERTIFICATE (DEMO)
# ========================================

data "aws_acm_certificate" "imported" {
  count = var.subdomain == "demo" ? 1 : 0

  domain      = "${var.subdomain}.${var.domain_name}"
  statuses    = ["ISSUED"]
  most_recent = true
}