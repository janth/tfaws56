terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"
      # https://developer.hashicorp.com/terraform/language/block/provider#using-an-alternate-provider-configuration-in-a-child-module
      configuration_aliases = [aws.aws6]
    }
  }
}

locals {
  moretags = merge(
    var.tags,
    {
      aws_current_region = data.aws_region.current.name,
      Project            = "tflab-with-modules"
    }
  )
}

resource "aws_s3_bucket" "mylab" {
  provider      = aws.aws6
  bucket        = var.bucket_name
  force_destroy = var.force_destroy

  # tags = var.tags
  tags = local.moretags

}

# resource "aws_s3_bucket_acl" "mylab" {
#   bucket = aws_s3_bucket.mylab.id
#   acl    = var.acl
# }

resource "aws_s3_bucket_versioning" "mylab" {
  provider = aws.aws6
  bucket   = aws_s3_bucket.mylab.id

  versioning_configuration {
    status = var.versioning ? "Enabled" : "Suspended"
  }
}


resource "aws_s3_bucket_server_side_encryption_configuration" "mylab" {
  provider = aws.aws6
  bucket   = aws_s3_bucket.mylab.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "mylab" {
  provider = aws.aws6
  bucket   = aws_s3_bucket.mylab.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
