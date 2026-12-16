terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.60" # EKS module 21.x needs >= 6.59
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }

  # Remote state: S3 bucket created once in B1. Versioned, encrypted, locked.
  backend "s3" {
    bucket       = "journal-tfstate-061051233558"
    key          = "capstone/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true # S3-native lock: two applies can never run at once
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "journal-capstone"
      ManagedBy = "terraform"
    }
  }
}