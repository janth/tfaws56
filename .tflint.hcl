config {
  call_module_type = "none"
}

tflint {
  required_version = ">= 0.55"
}

# tflint plugins
plugin "terraform" {
  enabled = true
  # preset  = "recommended"
  preset = "all"
}

plugin "aws" {
  enabled = true
  version = "0.45.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}

#####
## Plugin rules

# Terraform Rules
# https://github.com/terraform-linters/tflint-ruleset-terraform/blob/main/docs/rules/README.md

# The Terraform version is managed by Terragrunt so it isn't included in the Terraform config
# rule "terraform_required_version" {
#   enabled = false
# }

# Don't enforce creation of empty files when a module has no outputs or variables
rule "terraform_standard_module_structure" {
  enabled = false
}

rule "terraform_module_pinned_source" {
  enabled = false
}

rule "terraform_comment_syntax" {
  enabled = true
}

rule "terraform_required_providers" {
  enabled = false
}

rule "terraform_unused_required_providers" {
  enabled = false
}

# AWS Rules
# https://github.com/terraform-linters/tflint-ruleset-aws/blob/master/docs/rules/README.md

# rule "aws_acm_certificate_lifecycle" {
#   enabled = false
# }

# # Rule needs to be disabled due to enum value case inconsistencies
# rule "aws_dms_s3_endpoint_invalid_compression_type" {
#   enabled = false
# }

# # Rule needs to be disabled due to enum value case inconsistencies
# rule "aws_dms_s3_endpoint_invalid_date_partition_sequence" {
#   enabled = false
# }

# # Rule needs to be disabled due to enum value case inconsistencies
# rule "aws_dms_s3_endpoint_invalid_encryption_mode" {
#   enabled = false
# }

# # Avoids errant findings related to directory paths in generated configuration files
# rule "aws_iam_saml_provider_invalid_saml_metadata_document" {
#   enabled = false
# }

# # Rule needs to be disabled due to bad email regex in the linter rule
# rule "aws_guardduty_member_invalid_email" {
#   enabled = false
# }

# rule "aws_api_gateway_domain_name_invalid_security_policy" {
#   enabled = false
# }

# rule "aws_provider_missing_default_tags" {
#   enabled = true
#   tags = [
#     "Owner",
#     "System",
#     "Environment",
#     "Product"
#   ]
# }

