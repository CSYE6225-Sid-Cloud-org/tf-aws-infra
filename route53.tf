# ========================================
# ROUTE53 DNS CONFIGURATION
# ========================================
# Reference: https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html

# Data source for subdomain hosted zone
# For DEV: looks up dev.siddhanth-pai.me in DEV account
# For DEMO: looks up demo.siddhanth-pai.me in DEMO account
data "aws_route53_zone" "subdomain" {
  name         = var.subdomain != "" ? "${var.subdomain}.${var.domain_name}." : "${var.domain_name}."
  private_zone = false
}

# ========================================
# A RECORD - ALIAS TO LOAD BALANCER
# ========================================

resource "aws_route53_record" "webapp" {
  zone_id = data.aws_route53_zone.subdomain.zone_id
  name    = var.subdomain != "" ? "${var.subdomain}.${var.domain_name}" : var.domain_name
  type    = "A"

  alias {
    name                   = aws_lb.webapp.dns_name
    zone_id                = aws_lb.webapp.zone_id
    evaluate_target_health = true
  }

  depends_on = [aws_lb.webapp]
}