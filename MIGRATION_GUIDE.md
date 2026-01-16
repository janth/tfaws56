# AWS Provider v5 to v6 Migration Guide

## Overview

AWS Provider v6 introduces **Enhanced Region Support**, allowing you to manage resources across multiple regions without defining separate provider blocks. This is a major architectural change that simplifies multi-region infrastructure management.

## 🔑 Key Changes in v6

### 1. Enhanced Region Support (NEW)
- Most resources now support a top-level `region` argument
- Manage resources in different regions without multiple provider blocks
- Changing `region` forces resource replacement
- See: [Enhanced Region Support Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support)

### 2. Provider Version Constraints

#### Understanding Terraform Provider Versioning

**Critical Concept**: Terraform can only use **ONE version** of a provider in a root module at any given time. This is a fundamental limitation of Terraform's architecture.

**What This Means**:
- You cannot mix AWS Provider v5 and v6 in the same Terraform configuration
- Provider aliases (e.g., `aws.us-east-1`, `aws.eu-west-2`) are for different **configurations** of the **same version**, not different versions
- All modules in your Terraform project must use the same provider version

#### Common Misconception (Won't Work)

```hcl
# ❌ THIS DOES NOT WORK
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.100"  # Trying to use v5
    }
  }
}

provider "aws" {
  alias   = "aws5"
  version = "~> 5.100"  # ❌ Version constraint here is ignored
  region  = "us-east-1"
}

provider "aws" {
  alias   = "aws6"
  version = "~> 6.28"   # ❌ This will not use v6
  region  = "us-west-2"
}

# Both aliases will use the SAME version specified in required_providers
```

**Why It Fails**:
1. Provider version is determined by the `terraform.required_providers` block
2. The `version` argument in provider blocks is **ignored** (deprecated since Terraform 0.13)
3. Terraform downloads and uses exactly ONE version per provider source
4. All provider aliases of the same source share this single version

#### How Provider Aliases Actually Work

Provider aliases are for configuring the **same provider version** differently:

```hcl
# ✅ CORRECT - Same version, different configurations
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"  # Single version for ALL aws providers
    }
  }
}

# Primary region configuration
provider "aws" {
  region = "us-east-1"
}

# Secondary region configuration (same version)
provider "aws" {
  alias  = "west"
  region = "us-west-2"
}

# Backup region configuration (same version)
provider "aws" {
  alias  = "backup"
  region = "eu-west-1"
}

# Use different configurations
resource "aws_s3_bucket" "primary" {
  provider = aws          # Uses us-east-1
  bucket   = "primary-bucket"
}

resource "aws_s3_bucket" "secondary" {
  provider = aws.west     # Uses us-west-2, same provider version
  bucket   = "secondary-bucket"
}
```

#### Version Constraint Syntax

**Pessimistic Constraint (Recommended)**:
```hcl
version = "~> 6.28"
# Allows: 6.28.0, 6.28.1, 6.29.0, 6.99.0
# Blocks: 7.0.0 and above
# Means: "6.28 or higher, but less than 7.0"
```

**Range Constraint**:
```hcl
version = ">= 6.28.0, < 7.0.0"
# Explicitly allows 6.x versions
# Blocks 7.x
```

**Exact Version (Not Recommended)**:
```hcl
version = "6.28.0"
# Only allows exactly 6.28.0
# Cannot get patch updates
```

**Greater Than (Dangerous)**:
```hcl
version = ">= 6.28.0"
# Allows 6.28.0, 7.0.0, 8.0.0, etc.
# Could break on major version changes
```

#### Module Version Compatibility

When using modules, all must be compatible with the same provider version:

```hcl
# Root module - main.tf
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"
    }
  }
}

module "networking" {
  source = "./modules/networking"
  # This module MUST work with AWS provider v6.28
}

module "compute" {
  source = "./modules/compute"
  # This module MUST also work with AWS provider v6.28
}

# ❌ You CANNOT do this:
module "legacy_app" {
  source = "./modules/legacy_app"
  # This module needs v5 - NOT POSSIBLE in same root module
}
```

#### Inheritance and Nested Modules

Provider versions are inherited by child modules:

```hcl
# Root: main.tf
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"  # Defines version for entire project
    }
  }
}

# Module: modules/app/main.tf
# No required_providers block needed
# Inherits version from root module

resource "aws_instance" "app" {
  # Uses v6.28 from root module
  ami           = "ami-12345678"
  instance_type = "t2.micro"
}
```

**Best Practice**: Define provider version constraints ONLY in root modules, not in reusable modules.

#### Workspace-Level Limitations

Each Terraform workspace uses a single provider version:

```hcl
# Workspace 1: development
# Uses AWS Provider v6.28

# Workspace 2: staging
# Also uses AWS Provider v6.28

# You CANNOT have:
# - Workspace 1 using v5
# - Workspace 2 using v6
# Within the same Terraform configuration
```

#### Lock File and Version Pinning

The `.terraform.lock.hcl` file locks specific provider versions:

```hcl
# .terraform.lock.hcl
provider "registry.terraform.io/hashicorp/aws" {
  version     = "6.28.0"
  constraints = "~> 6.28"
  hashes = [
    "h1:abc123...",
  ]
}
```

**Commands**:
```bash
# Install and lock versions
terraform init

# Upgrade within constraints
terraform init -upgrade

# View current locked versions
cat .terraform.lock.hcl
```

#### Workaround: Separate Projects

If you **must** use v5 and v6 simultaneously, use separate Terraform projects:

```
infrastructure/
├── legacy-v5/
│   ├── main.tf          # version = "~> 5.100"
│   ├── .terraform.lock.hcl
│   └── terraform.tfstate
│
└── new-v6/
    ├── main.tf          # version = "~> 6.28"
    ├── .terraform.lock.hcl
    └── terraform.tfstate
```

Share data using remote state:

```hcl
# In v6 project
data "terraform_remote_state" "legacy" {
  backend = "s3"
  config = {
    bucket = "terraform-state"
    key    = "legacy-v5/terraform.tfstate"
    region = "us-east-1"
  }
}

# Use outputs from v5 project
resource "aws_security_group_rule" "example" {
  security_group_id        = aws_security_group.new.id
  source_security_group_id = data.terraform_remote_state.legacy.outputs.sg_id
}
```

#### Version Upgrade Strategy

**Gradual Migration Path**:

1. **Phase 1**: All on v5
```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.100"
    }
  }
}
```

2. **Phase 2**: Update code to be v6-compatible while still on v5
   - Fix deprecation warnings
   - Update resource syntax
   - Test everything still works

3. **Phase 3**: Upgrade to v6
```hcl
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"
    }
  }
}
```

4. **Phase 4**: Run `terraform init -upgrade` and test

#### Common Errors and Solutions

**Error**: "Could not load plugin"
```
Error: Failed to query available provider packages
Could not retrieve the list of available versions for provider hashicorp/aws
```
**Solution**: Check your `required_providers` block syntax

**Error**: "Provider produced inconsistent result after apply"
```
Error: Provider produced inconsistent result after apply
```
**Solution**: Version mismatch between state and current provider. Run `terraform init -upgrade` and `terraform apply -refresh-only`

**Error**: "Module is not compatible with provider version"
```
Error: Unsupported Terraform version
This module requires Terraform version >= 1.3.0
```
**Solution**: Update Terraform binary or adjust module version requirements

#### Best Practices

1. ✅ **DO**: Use pessimistic version constraints (`~>`)
2. ✅ **DO**: Define provider versions only in root modules
3. ✅ **DO**: Commit `.terraform.lock.hcl` to version control
4. ✅ **DO**: Test upgrades in non-production first
5. ✅ **DO**: Upgrade all modules together
6. ❌ **DON'T**: Try to use multiple provider versions
7. ❌ **DON'T**: Put version constraints in provider blocks
8. ❌ **DON'T**: Mix provider versions across modules
9. ❌ **DON'T**: Delete `.terraform.lock.hcl` (except when intentionally upgrading)

### 3. Migration Lifecycle Management
- Use `ignore_changes` to prevent unwanted state drift during migration
- See: [Terraform Lifecycle Documentation](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle#ignore_changes)

### 4. Breaking Changes Summary
- **Removed Services**: OpsWorks, SimpleDB, WorkLink
- **Deprecated Services**: Elastic Transcoder, CloudWatch Evidently, MediaStore, Kinesis Analytics SQL
- **Resource Changes**: Many resources have renamed/removed attributes
- **Data Source Changes**: Several data sources have breaking changes
- **Security**: `user_data` in EC2 instances no longer hashed (stored as plaintext)
- **Defaults Changed**: Redshift clusters now encrypted and private by default

---

## 🚀 Recommended Migration Strategy

### Prerequisites

Before upgrading to v6:

1. **Upgrade to latest v5.x first**: Run on the latest v5 version
2. **Clean state**: Run `terraform plan` and ensure:
   - No errors or unexpected changes
   - No deprecation warnings related to v6 changes
3. **Backup state files**: Create backups before proceeding
4. **Test in non-prod**: Verify migration in dev/staging first

### Phase 1: Upgrade Provider to v6

1. **Update provider version**:
```hcl
terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"  # Upgrade to v6
    }
  }
}

provider "aws" {
  region = "eu-west-2"  # Your primary region
}
```

2. **Initialize with new version**:
```bash
terraform init -upgrade
```

3. **Refresh state** (CRITICAL - Do this BEFORE editing configurations):
```bash
terraform apply -refresh-only
```

### Phase 2: Fix Breaking Changes

Review and fix any breaking changes that affect your configuration. Common issues:

#### API Gateway Deployments
If using `stage_name` in `aws_api_gateway_deployment`, migrate to explicit `aws_api_gateway_stage`:

```hcl
# Before
resource "aws_api_gateway_deployment" "example" {
  rest_api_id = aws_api_gateway_rest_api.example.id
  stage_name  = "prod"
}

# After
resource "aws_api_gateway_deployment" "example" {
  rest_api_id = aws_api_gateway_rest_api.example.id
}

resource "aws_api_gateway_stage" "prod" {
  stage_name    = "prod"
  rest_api_id   = aws_api_gateway_rest_api.example.id
  deployment_id = aws_api_gateway_deployment.example.id
}

# Import existing stage
# terraform import aws_api_gateway_stage.prod <rest_api_id>/<stage_name>
```

#### Batch Job Queues
Replace `compute_environments` with `compute_environment_order`:

```hcl
# Before
resource "aws_batch_job_queue" "example" {
  compute_environments = [aws_batch_compute_environment.example.arn]
  name                 = "example"
  priority             = 1
}

# After
resource "aws_batch_job_queue" "example" {
  compute_environment_order {
    compute_environment = aws_batch_compute_environment.example.arn
    order               = 0
  }
  name     = "example"
  priority = 1
}
```

#### EC2 Instances
- Remove `cpu_core_count` and `cpu_threads_per_core`, use `cpu_options` block instead
- Note: `user_data` is now stored as plaintext (not hashed) - avoid sensitive data

```hcl
# Before
resource "aws_instance" "example" {
  cpu_core_count         = 2
  cpu_threads_per_core   = 1
}

# After
resource "aws_instance" "example" {
  cpu_options {
    core_count       = 2
    threads_per_core = 1
  }
}
```

#### S3 Buckets
Use `bucket_region` instead of `region` for the bucket's actual region:

```hcl
# Data source
data "aws_s3_bucket" "example" {
  bucket = "my-bucket"
}

# Access bucket region
output "bucket_region" {
  value = data.aws_s3_bucket.example.bucket_region  # Not .region
}
```

#### Redshift Clusters
- `encrypted` now defaults to `true`
- `publicly_accessible` now defaults to `false`
- Remove `snapshot_copy` - use `aws_redshift_snapshot_copy` resource
- Remove `logging` - use `aws_redshift_logging` resource

#### EIP Resources
Replace `vpc` with `domain`:

```hcl
# Before
resource "aws_eip" "example" {
  vpc = true
}

# After
resource "aws_eip" "example" {
  domain = "vpc"
}
```

#### AMI Data Source
When using `most_recent = true`, must include `owner` or filter by `image-id`/`owner-id`:

```hcl
data "aws_ami" "example" {
  most_recent = true
  
  # Must add one of these:
  owners = ["amazon"]  # Option 1: Specify owner
  
  # OR Option 2: Filter by owner-id
  filter {
    name   = "owner-id"
    values = ["123456789012"]
  }
}
```

### Phase 3: Migrate from Multiple Provider Blocks to Region Argument

**Before (v5 approach with multiple provider blocks):**
```hcl
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

provider "aws" {
  alias  = "us_west_2"
  region = "us-west-2"
}

resource "aws_vpc" "primary" {
  provider   = aws.us_east_1
  cidr_block = "10.0.0.0/16"
}

resource "aws_vpc" "secondary" {
  provider   = aws.us_west_2
  cidr_block = "10.1.0.0/16"
}
```

**After (v6 approach with region argument):**
```hcl
provider "aws" {
  region = "us-east-1"  # Primary region
}

resource "aws_vpc" "primary" {
  region     = "us-east-1"  # Explicit region
  cidr_block = "10.0.0.0/16"
}

resource "aws_vpc" "secondary" {
  region     = "us-west-2"  # Different region, same provider
  cidr_block = "10.1.0.0/16"
}
```

### Phase 3: Handle State Changes with ignore_changes

During migration, you may encounter state drift. Use `ignore_changes` temporarily:

```hcl
resource "aws_s3_bucket" "example" {
  bucket = "my-bucket"
  region = "us-east-1"
  
  lifecycle {
    ignore_changes = [
      tags_all  # Ignore default tags behavior changes
    ]
  }
}
```

**Remove `ignore_changes` after migration is stable.**

---

## 📋 Before & After Examples

### Example 1: Cross-Region VPC Peering

**Before (v5):**
```hcl
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

provider "aws" {
  alias  = "us_west_2"
  region = "us-west-2"
}

resource "aws_vpc" "main" {
  provider   = aws.us_east_1
  cidr_block = "10.0.0.0/16"
}

resource "aws_vpc" "peer" {
  provider   = aws.us_west_2
  cidr_block = "10.1.0.0/16"
}

resource "aws_vpc_peering_connection" "example" {
  provider      = aws.us_east_1
  vpc_id        = aws_vpc.main.id
  peer_vpc_id   = aws_vpc.peer.id
  peer_region   = "us-west-2"
  auto_accept   = false
}
```

**After (v6):**
```hcl
provider "aws" {
  region = "us-east-1"
}

resource "aws_vpc" "main" {
  region     = "us-east-1"
  cidr_block = "10.0.0.0/16"
}

resource "aws_vpc" "peer" {
  region     = "us-west-2"
  cidr_block = "10.1.0.0/16"
}

resource "aws_vpc_peering_connection" "example" {
  region      = "us-east-1"
  vpc_id      = aws_vpc.main.id
  peer_vpc_id = aws_vpc.peer.id
  peer_region = "us-west-2"
  auto_accept = false
}
```

### Example 2: S3 Bucket Replication

**Before (v5):**
```hcl
provider "aws" {
  alias  = "primary"
  region = "us-east-1"
}

provider "aws" {
  alias  = "replica"
  region = "us-west-2"
}

resource "aws_s3_bucket" "primary" {
  provider = aws.primary
  bucket   = "my-primary-bucket"
}

resource "aws_s3_bucket" "replica" {
  provider = aws.replica
  bucket   = "my-replica-bucket"
}

resource "aws_s3_bucket_replication_configuration" "example" {
  provider = aws.primary
  bucket   = aws_s3_bucket.primary.id
  # ... replication rules
}
```

**After (v6):**
```hcl
provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "primary" {
  region = "us-east-1"
  bucket = "my-primary-bucket"
}

resource "aws_s3_bucket" "replica" {
  region = "us-west-2"
  bucket = "my-replica-bucket"
}

resource "aws_s3_bucket_replication_configuration" "example" {
  region = "us-east-1"
  bucket = aws_s3_bucket.primary.id
  # ... replication rules
}
```

---

## ⚠️ Critical Breaking Changes by Resource

### Removed Resources (Must Delete Before Upgrade)

These resources have been completely removed:

#### OpsWorks (End of Life)
- `aws_opsworks_*` (all 17 resources)

#### SimpleDB (No SDK Support)
- `aws_simpledb_domain`

#### WorkLink (Dropped Support)
- `aws_worklink_fleet`
- `aws_worklink_website_certificate_authority_association`

#### Redshift Service Account
- `aws_redshift_service_account` - Use service principal name in IAM policies instead

### Deprecated Resources (Will be Removed in Future)

#### Elastic Transcoder (EOL Nov 13, 2025)
- `aws_elastictranscoder_pipeline`
- `aws_elastictranscoder_preset`
- **Migration**: Use AWS Elemental MediaConvert

#### CloudWatch Evidently (EOL Oct 17, 2025)
- `aws_evidently_feature`
- `aws_evidently_launch`
- `aws_evidently_project`
- `aws_evidently_segment`
- **Migration**: Use AWS AppConfig Feature Flags

#### MediaStore (EOL Nov 13, 2025)
- `aws_media_store_container`
- `aws_media_store_container_policy`
- **Migration**: Use S3 or MediaPackage

#### Kinesis Analytics SQL (EOL Jan 27, 2026)
- `aws_kinesis_analytics_application`
- **Migration**: Use `aws_kinesisanalyticsv2_application` for Apache Flink

### Attribute Renames and Deprecations

#### Region-Related Changes
Resources where `region` is deprecated (use new attribute name):

| Resource | Old Attribute | New Attribute |
|----------|--------------|---------------|
| `aws_cloudformation_stack_set_instance` | `region` | `stack_set_instance_region` |
| `aws_config_aggregate_authorization` | `region` | `authorized_aws_region` |
| `aws_dx_hosted_connection` | `region` | `connection_region` |
| `aws_servicequotas_template` | `region` | `aws_region` |
| `aws_ssmincidents_replication_set` | `region` | `regions` |

#### Data Sources with Region Changes
| Data Source | Old Attribute | New Attribute |
|-------------|--------------|---------------|
| `aws_region` | `name` | `region` |
| `aws_s3_bucket` | `region` | `bucket_region` |
| `aws_vpc_endpoint_service` | `region` | `service_region` |
| `aws_vpc_peering_connection` | `region` | `requester_region` |

### Removed Attributes

#### API Gateway
- `aws_api_gateway_deployment`: Removed `stage_name`, `stage_description`, `canary_settings`, `invoke_url`, `execution_arn`
- `aws_api_gateway_account`: Removed `reset_on_delete`

#### Batch
- `aws_batch_compute_environment`: `compute_environment_name` → `name`
- `aws_batch_job_queue`: `compute_environments` → `compute_environment_order` blocks

#### DMS
- `aws_dms_endpoint`: Removed `s3_settings` - use `aws_dms_s3_endpoint` resource

#### ECS
- `aws_ecs_task_definition`: Removed `inference_accelerator` (Elastic Inference EOL)
- Data sources `aws_ecs_task_definition`, `aws_ecs_task_execution`: Removed `inference_accelerator*`

#### EC2
- `aws_eip`: `vpc` → `domain`
- `aws_instance`: Removed `cpu_core_count`, `cpu_threads_per_core` - use `cpu_options` block
- `aws_instance`: `user_data` no longer hashed (stored as plaintext)
- `aws_launch_template`: Removed `elastic_gpu_specifications` and `elastic_inference_accelerator`
- `aws_spot_instance_request`: Removed `block_duration_minutes`

#### EKS
- `aws_eks_addon`: `resolve_conflicts` → `resolve_conflicts_on_create` and `resolve_conflicts_on_update`

#### Direct Connect
- `aws_dx_gateway_association`: `vpn_gateway_id` → `associated_gateway_id`

#### Database
- `aws_db_instance`: Cannot use `character_set_name` with `replicate_source_db`, `restore_to_point_in_time`, `s3_import`, or `snapshot_identifier`

#### Flow Logs
- `aws_flow_log`: `log_group_name` → `log_destination`

#### GuardDuty
- `aws_guardduty_detector`: `datasources` → use `aws_guardduty_detector_feature` resource
- `aws_guardduty_organization_configuration`: Removed `auto_enable`, `auto_enable_organization_members` now required

#### OpenSearch
- `aws_opensearch_domain`: Removed `kibana_endpoint` - use `/_dashboards/` path on domain endpoint
- Data source `aws_opensearch_domain`: Same change

#### Redshift
- `aws_redshift_cluster`: 
  - `encrypted` now defaults to `true`
  - `publicly_accessible` now defaults to `false`
  - Removed `snapshot_copy` - use `aws_redshift_snapshot_copy` resource
  - Removed `logging` - use `aws_redshift_logging` resource
  - `cluster_public_key`, `cluster_revision_number`, `endpoint` are now read-only

#### ElastiCache
- `aws_elasticache_replication_group`: `auth_token_update_strategy` has no default - must be set if `auth_token` is used
- `aws_elasticache_*`: `engine` values must be lowercase (uppercase deprecated for v7)

#### SageMaker
- `aws_sagemaker_notebook_instance`: Removed `accelerator_types` - use Inferentia instance types
- `aws_sagemaker_image_version`: Import ID format changed

#### SSM
- `aws_ssm_association`: `instance_id` → `targets`

#### Cost and Usage Report
- `aws_cur_report_definition`: `s3_prefix` is now required

#### Identity Store
- Data sources `aws_identitystore_group` and `aws_identitystore_user`: `filter` → `alternate_identifier`

### Nullable Boolean Changes

Resources with boolean attributes that previously accepted `0`/`1` now only accept `true`/`false`:

| Resource | Affected Attributes |
|----------|-------------------|
| `aws_elasticache_cluster` | `auto_minor_version_upgrade` |
| `aws_elasticache_replication_group` | `at_rest_encryption_enabled`, `auto_minor_version_upgrade` |
| `aws_launch_template` | Multiple EBS and network interface booleans |
| `aws_lb_target_group` / `aws_alb_target_group` | `preserve_client_ip` |

### Nested Block Structure Changes

These resources changed from single-nested to list-of-nested blocks. Add `[0]` index when referencing:

**Example**: `action.authenticate_cognito.scope` → `action.authenticate_cognito[0].scope`

- `aws_bedrock_model_invocation_logging_configuration`: `logging_config.*`
- `aws_elbv2_listener_rule`: `action.*`, `condition.*`
- `aws_opensearchserverless_security_config`: `saml_options`
- `aws_paymentcryptography_key`: `key_attributes.*`
- `aws_rekognition_stream_processor`: `regions_of_interest.bounding_box`
- `aws_resiliencehub_resiliency_policy`: `policy.*`
- `aws_verifiedpermissions_schema`: `definition`

### Import ID Format Changes

| Resource | New Import Format |
|----------|------------------|
| `aws_appflow_connector_profile` | Use `name` |
| `aws_appflow_flow` | Use `name` |
| `aws_cognito_user_in_group` | `user_pool_id,group_name,username` (comma-delimited) |
| `aws_sagemaker_image_version` | `image_name,version` (comma-delimited) |
| Resources with `region` | Append `@<region>` to ID: `vpc-id@us-east-1` |

---

## ⚠️ Important Considerations

### Resources That Don't Support `region`

#### Global Services (No `region` argument)
These services are global and don't get a `region` argument:
- IAM (`aws_iam_*`)
- Route 53 (`aws_route53_*`)
- CloudFront (`aws_cloudfront_*`)
- Organizations (`aws_organizations_*`)
- Global Accelerator (`aws_globalaccelerator_*`)
- WAF Classic (`aws_waf_*`)
- [Full list](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support#global-services)

#### Resources with Deprecated `region`
These had `region` before v6 (now deprecated):
- `aws_cloudformation_stack_set_instance`
- `aws_config_aggregate_authorization`
- `aws_region` (data source)
- `aws_s3_bucket` (data source)
- `aws_ssmincidents_replication_set`
- [Full list](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support#resources-deprecating-region)

### Importing Resources with Region

To import a resource in a specific region, append `@<region>` to the import ID:

```bash
terraform import aws_vpc.test vpc-a01106c2@eu-west-1
```

---

## 🛡️ Using ignore_changes During Migration

### When to Use ignore_changes

Use `ignore_changes` to prevent Terraform from detecting changes during migration:

```hcl
resource "aws_instance" "example" {
  ami           = "ami-12345678"
  instance_type = "t2.micro"
  
  lifecycle {
    ignore_changes = [
      tags,      # Ignore tag changes
      tags_all,  # Ignore default tags (v5/v6 behavior may differ)
    ]
  }
}
```

### Common Use Cases

#### 1. Ignore All Changes (Temporary)
```hcl
lifecycle {
  ignore_changes = all
}
```

#### 2. Ignore Specific Attributes
```hcl
lifecycle {
  ignore_changes = [
    tags,
    user_data,  # If modified externally
    ami,        # If you want to prevent replacement
  ]
}
```

#### 3. Ignore Computed Attributes That Changed Format
```hcl
resource "aws_security_group" "example" {
  lifecycle {
    ignore_changes = [
      description,  # If description format changed in v6
    ]
  }
}
```

### Best Practices for ignore_changes

✅ **DO:**
- Document why you're using `ignore_changes`
- Use it temporarily during migration
- Be specific about which attributes to ignore
- Review and remove after migration is complete

❌ **DON'T:**
- Use `ignore_changes = all` permanently
- Ignore changes without understanding why they occur
- Use it to mask real configuration drift
- Forget to remove it after migration

### Documentation Links
- [Terraform Lifecycle Meta-Arguments](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle)
- [ignore_changes Reference](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle#ignore_changes)

---

## 🔄 Alternative: Separate Terraform Projects

If you MUST run v5 and v6 simultaneously (not recommended):

```
project/
├── infrastructure-v5/
│   ├── main.tf (uses provider v5)
│   ├── terraform.tfstate
│   └── modules/
└── infrastructure-v6/
    ├── main.tf (uses provider v6)
    ├── terraform.tfstate
    └── modules/
```

Share data between them using remote state:
```hcl
# In v6 project
data "terraform_remote_state" "v5_infra" {
  backend = "s3"
  config = {
    bucket = "my-terraform-state"
    key    = "v5-infra/terraform.tfstate"
  }
}

resource "aws_security_group_rule" "example" {
  source_security_group_id = data.terraform_remote_state.v5_infra.outputs.sg_id
}
```

---

## ✅ Migration Checklist

### Pre-Migration
- [ ] Review [v6 Upgrade Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/version-6-upgrade)
- [ ] Review [Enhanced Region Support](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support)
- [ ] Upgrade to latest v5.x version first
- [ ] Run `terraform plan` on v5 - ensure no errors or deprecation warnings
- [ ] Backup current state files
- [ ] Identify removed/deprecated resources in your code
- [ ] Review all breaking changes relevant to your resources

### Migration Phase 1: Version Upgrade
- [ ] Test migration in non-production environment
- [ ] Update provider version to `~> 6.28` in `terraform` block
- [ ] Run `terraform init -upgrade`
- [ ] Run `terraform apply -refresh-only` (CRITICAL STEP)
- [ ] Review refresh output for unexpected changes

### Migration Phase 2: Fix Breaking Changes
- [ ] Update API Gateway deployments (if using `stage_name`)
- [ ] Update Batch job queues (if using `compute_environments`)
- [ ] Update EC2 instances (if using `cpu_core_count`/`cpu_threads_per_core`)
- [ ] Update EIPs (change `vpc` to `domain`)
- [ ] Update AMI data sources (add `owner` when using `most_recent`)
- [ ] Update S3 bucket references (use `bucket_region` instead of `region`)
- [ ] Update Redshift clusters (review new defaults)
- [ ] Update EKS addons (update `resolve_conflicts` attribute)
- [ ] Update ElastiCache (ensure `engine` is lowercase, handle `auth_token_update_strategy`)
- [ ] Update SSM associations (change `instance_id` to `targets`)
- [ ] Update nested block references (add `[0]` index where needed)
- [ ] Update boolean values (change `0`/`1` to `true`/`false`)
- [ ] Update import commands (use new ID formats)

### Migration Phase 3: Region Support (Optional)
- [ ] Identify resources using multiple provider blocks
- [ ] Replace `provider` meta-arguments with `region` arguments
- [ ] Remove unused provider aliases
- [ ] Test cross-region resources

### Migration Phase 4: Cleanup
- [ ] Add `ignore_changes` for problematic attributes (temporarily)
- [ ] Run `terraform plan` to verify no unexpected changes
- [ ] Apply changes incrementally (one resource type at a time)
- [ ] Run `terraform plan` after each apply
- [ ] Remove `ignore_changes` after migration stabilizes
- [ ] Update documentation for your team

### Post-Migration
- [ ] Test in production with small, safe changes first
- [ ] Monitor for any unexpected behavior
- [ ] Document custom migration steps taken
- [ ] Remove deprecated resource references
- [ ] Plan migration away from EOL services

### Deprecated Services to Migrate From
- [ ] Elastic Transcoder → MediaConvert (EOL Nov 13, 2025)
- [ ] CloudWatch Evidently → AppConfig Feature Flags (EOL Oct 17, 2025)
- [ ] MediaStore → S3 or MediaPackage (EOL Nov 13, 2025)
- [ ] Kinesis Analytics SQL → Kinesis Analytics v2/Flink (EOL Jan 27, 2026)

---

## 📚 Additional Resources

- [AWS Provider v6 Upgrade Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/version-6-upgrade)
- [Enhanced Region Support Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support)
- [Terraform Lifecycle Meta-Arguments](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle)
- [AWS Provider Default Tags](https://registry.terraform.io/providers/hashicorp/aws/latest/docs#default_tags)
- [Resource Tagging Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/resource-tagging)

---

## 🆘 Troubleshooting

### Issue: State drift after upgrade
**Symptom**: Terraform shows unexpected changes after refresh  
**Solution**: 
- Use `ignore_changes` temporarily on affected attributes
- Review the breaking changes section for renamed attributes
- Check if nested blocks need `[0]` indexing

### Issue: Multiple provider configurations conflict
**Symptom**: Provider version mismatch errors  
**Solution**: Migrate to single provider with `region` arguments per resource

### Issue: Import fails with old ID format
**Symptom**: Import command returns error  
**Solution**: 
- For region-aware resources: Use `@<region>` syntax (e.g., `vpc-id@us-east-1`)
- For comma-delimited IDs: Use new format (e.g., `image_name,version`)
- Check the "Import ID Format Changes" table above

### Issue: Global resources show region changes
**Symptom**: Plan shows region changes on IAM, Route53, CloudFront resources  
**Solution**: These resources don't support `region` - check [non-region-aware resources](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support#nonregion-aware-resources)

### Issue: Removed resource still in state
**Symptom**: Terraform references removed resource (OpsWorks, SimpleDB, WorkLink)  
**Solution**: 
- Remove from state: `terraform state rm <resource_address>`
- Or use `removed` block in configuration to track removal

### Issue: API Gateway deployment stage missing
**Symptom**: Stage not found after migration  
**Solution**: 
- Create explicit `aws_api_gateway_stage` resource
- Import existing stage: `terraform import aws_api_gateway_stage.name rest_api_id/stage_name`

### Issue: Boolean validation error
**Symptom**: Error about `0` or `1` values in boolean fields  
**Solution**: Replace `0` → `false` and `1` → `true` in affected attributes

### Issue: Nested block reference error
**Symptom**: Cannot access attribute like `logging_config.log_group_name`  
**Solution**: Add index: `logging_config[0].log_group_name`

### Issue: AMI data source fails
**Symptom**: Error when using `most_recent = true` without owner  
**Solution**: 
- Add `owners = ["amazon"]` or specific owner ID
- Or add filter for `owner-id`
- Or set `allow_unsafe_filter = true` (not recommended)

### Issue: Redshift cluster wants to recreate
**Symptom**: Plan shows replacement of Redshift cluster  
**Solution**: 
- Review new defaults (`encrypted = true`, `publicly_accessible = false`)
- May need to explicitly set these to match current state
- Use `ignore_changes` temporarily if needed

### Issue: User data hash changes
**Symptom**: EC2 instance shows `user_data` change  
**Solution**: 
- v6 stores `user_data` as plaintext (not hashed)
- This is a known breaking change
- Ensure no sensitive data in `user_data`
- Use `ignore_changes = [user_data]` if needed

### Issue: S3 global endpoint deprecation warning
**Symptom**: Warning about `s3_us_east_1_regional_endpoint`  
**Solution**: 
- Remove `s3_us_east_1_regional_endpoint` from provider config
- Or set it to `regional` instead of `legacy`

### Issue: ElastiCache auth token error
**Symptom**: `auth_token_update_strategy` validation error  
**Solution**: Must explicitly set `auth_token_update_strategy` when using `auth_token`

---

## 📚 Additional Resources

### Official Documentation
- [AWS Provider v6 Upgrade Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/version-6-upgrade) - Complete breaking changes reference
- [Enhanced Region Support Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/enhanced-region-support) - Multi-region management
- [Terraform Lifecycle Meta-Arguments](https://developer.hashicorp.com/terraform/language/meta-arguments/lifecycle) - ignore_changes and more
- [AWS Provider Default Tags](https://registry.terraform.io/providers/hashicorp/aws/latest/docs#default_tags) - Tag management
- [Resource Tagging Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/resource-tagging) - Best practices

### Migration Guides
- [Version 5 Upgrade Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/version-5-upgrade) - If coming from v4
- [Version 4 Upgrade Guide](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/version-4-upgrade) - If coming from v3

### Service Migration Guides
- [Elastic Transcoder → MediaConvert](https://aws.amazon.com/blogs/media/migrating-workflows-from-amazon-elastic-transcoder-to-aws-elemental-mediaconvert/)
- [CloudWatch Evidently → AppConfig](https://aws.amazon.com/blogs/mt/using-aws-appconfig-feature-flags/)
- [Kinesis Analytics SQL → Flink](https://aws.amazon.com/blogs/big-data/migrate-from-amazon-kinesis-data-analytics-for-sql-to-amazon-managed-service-for-apache-flink-and-amazon-managed-service-for-apache-flink-studio/)

### AWS Service EOL Announcements
- [OpsWorks Stacks EOL](https://docs.aws.amazon.com/opsworks/latest/userguide/stacks-eol-faqs.html)
- [Elastic Transcoder EOL](https://aws.amazon.com/blogs/media/support-for-amazon-elastic-transcoder-ending-soon/)
- [CloudWatch Evidently EOL](https://aws.amazon.com/blogs/mt/support-for-amazon-cloudwatch-evidently-ending-soon/)
- [MediaStore EOL](https://aws.amazon.com/blogs/media/support-for-aws-elemental-mediastore-ending-soon/)
- [Kinesis Analytics SQL EOL](https://docs.aws.amazon.com/kinesisanalytics/latest/dev/discontinuation.html)

---

**Last Updated**: January 16, 2026  
**AWS Provider Version**: v6.28.0
**Terraform Version**: >= 1.3.0
