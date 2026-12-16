data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

# Private network (lesson 10): nodes and database have no public IPs.
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.9"

  name = "journal"
  cidr = "10.20.0.0/16"
  azs  = local.azs

  public_subnets   = ["10.20.101.0/24", "10.20.102.0/24"] # load balancer + NAT only
  private_subnets  = ["10.20.1.0/24", "10.20.2.0/24"]     # EKS nodes and pods
  database_subnets = ["10.20.21.0/24", "10.20.22.0/24"]   # RDS, no internet route

  enable_nat_gateway = true # nodes pull images and reach AWS APIs through it
  single_nat_gateway = true # one NAT keeps the lab cheap

  # Tags the load balancer controller uses to pick subnets
  public_subnet_tags  = { "kubernetes.io/role/elb" = 1 }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = 1 }

  # Phase 6: VPC Flow Logs (who talked to whom, ACCEPT or REJECT). Metadata only, kept 1 day.
  enable_flow_log                                 = true
  create_flow_log_cloudwatch_log_group            = true
  create_flow_log_cloudwatch_iam_role             = true
  flow_log_max_aggregation_interval               = 60
  flow_log_cloudwatch_log_group_retention_in_days = 1
}