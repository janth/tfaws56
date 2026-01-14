terraform {
  required_version = ">= 1.3.0"
}

provider "aws" {
  alias  = "aws5"
  region = "eu-west-2"
  # version = "~> 5.100"
}

provider "aws" {
  alias  = "aws6"
  region = "eu-west-2"
  # version = "~> 6.28"
}

module "aws5" {
  source = "./modules/aws5"

  # Override settings in module
  # region = "us-west-2"
  providers = {
    aws.aws5 = aws.aws5
    version  = "~> 5.100"
  }
}

module "aws6" {
  source = "./modules/aws6"
  providers = {
    aws.aws6 = aws.aws6
    version  = "~> 6.28"
  }
}
