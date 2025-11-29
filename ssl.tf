# ========================================
# SSL CERTIFICATE DATA SOURCE FOR DEMO
# ========================================

data "aws_acm_certificate" "demo" {
  count = var.subdomain == "demo" && var.enable_https ? 1 : 0

  domain   = "demo.siddhanth-pai.me"
  statuses = ["ISSUED"]

  most_recent = true
}

# ========================================
# SSL CERTIFICATE FOR DEV (AUTO-GENERATED)
# ========================================

resource "aws_acm_certificate" "dev" {
  count = var.subdomain == "dev" && var.enable_https ? 1 : 0

  domain_name       = "dev.siddhanth-pai.me"
  validation_method = "DNS"

  tags = merge({
    Name = "${var.name_prefix}-${random_id.suffix.hex}-ssl-cert"
  }, var.tags)

  lifecycle {
    create_before_destroy = true
  }
}

# DNS validation records for DEV
resource "aws_route53_record" "dev_cert_validation" {
  for_each = var.subdomain == "dev" && var.enable_https ? {
    for dvo in aws_acm_certificate.dev[0].domain_validation_options : dvo.domain_name => {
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
}

resource "aws_acm_certificate_validation" "dev" {
  count = var.subdomain == "dev" && var.enable_https ? 1 : 0

  certificate_arn         = aws_acm_certificate.dev[0].arn
  validation_record_fqdns = [for record in aws_route53_record.dev_cert_validation : record.fqdn]
}