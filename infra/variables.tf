variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "journal-eks"
}

variable "domain_name" {
  description = "Your Route 53 domain, for example example.com (the API lives at api.<domain>)"
  type        = string
}

variable "github_repo" {
  description = "GitHub repo allowed to deploy, as owner/name"
  type        = string
  default     = "Teroindian/journal-starter"
}

variable "alb_dns_name" {
  description = "Load balancer DNS name created by the Gateway (filled in during Stage C, empty before)"
  type        = string
  default     = ""
}

variable "alert_email" {
  description = "Email address that receives the 5xx alarm (used in Stage E)"
  type        = string
  default     = ""
}