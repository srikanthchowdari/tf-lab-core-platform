# terraform.tf
# Terraform configuration for providers and backend
# Configures AWS provider and S3 backend for state management

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.0"
    }
  }

  backend "s3" {
    bucket         = "tf-lab-core-platform-state"
    key            = "core-platform/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "tf-lab-state-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "tf-lab-core-platform"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}
