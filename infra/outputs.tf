output "region" {
  value = var.region
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "ecr_repository_url" {
  value = aws_ecr_repository.journal_api.repository_url
}

output "db_address" {
  value = aws_db_instance.journal.address
}

output "db_secret_arn" {
  description = "Secrets Manager secret holding the RDS master password"
  value       = aws_db_instance.journal.master_user_secret[0].secret_arn
}

output "certificate_arn" {
  value = aws_acm_certificate_validation.api.certificate_arn
}

output "deploy_role_arn" {
  value = aws_iam_role.github_deploy.arn
}

output "api_url" {
  value = "https://api.${var.domain_name}"
}