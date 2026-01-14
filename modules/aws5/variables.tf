# variable "region" {
#   description = "AWS region"
#   type        = string
#   default     = "eu-west-2" # London
# }

variable "bucket_name" {
  description = "Name of the S3 bucket to create"
  type        = string
  default     = "lab-module-aws5"
}

# variable "acl" {
#   description = "ACL for the bucket"
#   type        = string
#   default     = "private"
# }

variable "force_destroy" {
  description = "Whether to force destroy bucket when removing"
  type        = bool
  default     = false
}

variable "versioning" {
  description = "Enable bucket versioning"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags to apply to the bucket"
  type        = map(string)
  default = {
    CreatedBy = "terraform-lab-aws5"
  }
}
