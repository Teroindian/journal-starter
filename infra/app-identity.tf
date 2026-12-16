# ---------- Journal API workload identity (Phase 6) ----------
# The API pods get their own IAM role through Pod Identity. It can read exactly
# two secrets and nothing else. Image pulls stay on the node role (ECR read-only).

# Password for the least-privilege database role journal_app
resource "random_password" "db_app" {
  length  = 32
  special = false # letters and digits only: safe inside a URL
}

resource "aws_secretsmanager_secret" "database_url" {
  name                    = "journal/database-url"
  description             = "DATABASE_URL for the journal_app database role"
  recovery_window_in_days = 0 # lab: removed at once by terraform destroy
}

resource "aws_secretsmanager_secret_version" "database_url" {
  secret_id     = aws_secretsmanager_secret.database_url.id
  secret_string = "postgresql://journal_app:${random_password.db_app.result}@${aws_db_instance.journal.address}:5432/${aws_db_instance.journal.db_name}?sslmode=require"
}

# Container only: the value is copied in once with the CLI, so it is never in code or state
resource "aws_secretsmanager_secret" "openai_api_key" {
  name                    = "journal/openai-api-key"
  description             = "OpenAI API key for the Journal API"
  recovery_window_in_days = 0
}

data "aws_iam_policy_document" "journal_api_secrets" {
  statement {
    sid     = "ReadOwnSecretsOnly"
    effect  = "Allow"
    actions = ["secretsmanager:GetSecretValue"]
    resources = [
      aws_secretsmanager_secret.database_url.arn,
      aws_secretsmanager_secret.openai_api_key.arn,
    ]
  }
}

resource "aws_iam_role" "journal_api" {
  name               = "journal-api"
  description        = "Workload identity for the Journal API pods"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

resource "aws_iam_role_policy" "journal_api_secrets" {
  name   = "read-own-secrets"
  role   = aws_iam_role.journal_api.id
  policy = data.aws_iam_policy_document.journal_api_secrets.json
}

resource "aws_eks_pod_identity_association" "journal_api" {
  cluster_name    = module.eks.cluster_name
  namespace       = "journal"
  service_account = "journal-api"
  role_arn        = aws_iam_role.journal_api.arn
}