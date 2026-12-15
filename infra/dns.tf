# Hosted zone created automatically when you registered the domain in Route 53
data "aws_route53_zone" "main" {
  name         = var.domain_name
  private_zone = false
}

# Trusted TLS certificate for api.<domain>, validated through DNS (free with ACM)
resource "aws_acm_certificate" "api" {
  domain_name       = "api.${var.domain_name}"
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.api.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      type   = dvo.resource_record_type
      record = dvo.resource_record_value
    }
  }

  zone_id         = data.aws_route53_zone.main.zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "api" {
  certificate_arn         = aws_acm_certificate.api.arn
  validation_record_fqdns = [for r in aws_route53_record.cert_validation : r.fqdn]
}

# api.<domain> -> the load balancer the Gateway creates (only after Stage C fills alb_dns_name)
resource "aws_route53_record" "api" {
  count = var.alb_dns_name == "" ? 0 : 1

  zone_id = data.aws_route53_zone.main.zone_id
  name    = "api.${var.domain_name}"
  type    = "CNAME"
  ttl     = 60
  records = [var.alb_dns_name]
}