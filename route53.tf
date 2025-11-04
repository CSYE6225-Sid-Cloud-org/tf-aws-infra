# ========================================
# ROUTE53 DNS CONFIGURATION
# ========================================

data "aws_route53_zone" "selected" {
  name         = "${var.domain_name}."
  private_zone = false
}

resource "aws_route53_record" "webapp" {
  zone_id = data.aws_route53_zone.selected.zone_id
  name    = var.subdomain != "" ? "${var.subdomain}.${var.domain_name}" : var.domain_name
  type    = "A"
  ttl     = 60
  records = [aws_instance.webapp.public_ip]

  depends_on = [aws_instance.webapp]
}