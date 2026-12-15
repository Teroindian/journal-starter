module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.30"

  name               = var.cluster_name
  kubernetes_version = "1.37"

  # API reachable from your PC and GitHub Actions; every call still needs IAM auth
  endpoint_public_access = true

  # You (terence-admin1, running Terraform) become cluster admin
  enable_cluster_creator_admin_permissions = true

  # Skip the extra KMS key (cost + 30-day deletion wait); EKS still encrypts by default
  create_kms_key    = false
  encryption_config = null

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  addons = {
    coredns                = {}
    eks-pod-identity-agent = { before_compute = true }
    kube-proxy             = {}
    vpc-cni                = { before_compute = true }
  }

  eks_managed_node_groups = {
    default = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["t3.medium"]
      min_size       = 2
      max_size       = 2
      desired_size   = 2
    }
  }

  # The GitHub deploy job may only change things in the journal namespace
  access_entries = {
    github_deploy = {
      principal_arn = aws_iam_role.github_deploy.arn
      policy_associations = {
        edit_journal = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
          access_scope = {
            type       = "namespace"
            namespaces = ["journal"]
          }
        }
      }
    }
  }
}