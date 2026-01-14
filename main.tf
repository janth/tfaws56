terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.100"
    }
  }
}

provider "aws" {
  region = "eu-west-2"
}

module "aws5" {
  source = "./modules/aws5"

  # Override settings in module
  # region = "us-west-2"

}

# Temporarily disabled - will enable after migrating aws5 module to v6-compatible code
# module "aws6" {
#   source = "./modules/aws6"
# }
