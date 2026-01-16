output "bucket_id" {
  description = "S3 bucket id"
  value       = aws_s3_bucket.mylab.id
}

output "bucket_arn" {
  description = "S3 bucket ARN"
  value       = aws_s3_bucket.mylab.arn
}

output "bucket_domain_name" {
  description = "S3 bucket domain name"
  value       = aws_s3_bucket.mylab.bucket_domain_name
}

output "bucket_region" {
  description = "AWS region of the bucket"
  value       = data.aws_region.current.region
}

output "bucket_tags" {
  description = "Tags applied to the bucket"
  value       = aws_s3_bucket.mylab.tags
}

output "data_region_name" {
  description = "Current AWS region name from data source data.aws_region.current"
  value       = data.aws_region.current.region
}
