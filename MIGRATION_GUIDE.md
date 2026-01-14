# AWS Provider v5 to v6 Migration Guide

## The Challenge
Terraform cannot have two different versions of the same provider installed simultaneously in one root module. Provider aliases (like `aws.aws5` and `aws.aws6`) are for different **configurations** of the same provider version, not different versions.

## Recommended Approach: Gradual Code Migration

### Phase 1: Make Code v6-Compatible (While on v5)
1. Keep provider at v5 for ALL modules
2. Update each module's code to be v6-compatible:
   - Add explicit `region` to resources that need it
   - Update deprecated arguments
   - Test each module still works with v5

### Phase 2: Upgrade Provider Version
Once all module code is v6-compatible:
1. Change root provider requirement from `~> 5.100` to `~> 6.28`
2. Run `terraform init -upgrade`
3. Run `terraform plan` to verify no unexpected changes
4. Apply if needed

## Example: Current Structure (Won't Work)

```hcl
# main.tf - THIS DOESN'T WORK
terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      # Can't specify multiple versions here
    }
  }
}

provider "aws" {
  alias = "aws5"
  # Terraform will use ONE version for both aliases
}

provider "aws" {
  alias = "aws6"
  # This will use the SAME version as above
}
```

## Correct Structure: Gradual Migration

```hcl
# main.tf - Step 1: Everything on v5
terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.100"  # Single version for all
    }
  }
}

provider "aws" {
  region = "eu-west-2"
}

# Migrate modules one at a time
module "s3_buckets" {
  source = "./modules/s3"
  # Make this module's code v6-compatible while using v5
}
```

After all modules are v6-compatible:

```hcl
# main.tf - Step 2: Upgrade to v6
terraform {
  required_version = ">= 1.3.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.28"  # Now upgrade
    }
  }
}

provider "aws" {
  region = "eu-west-2"
}

module "s3_buckets" {
  source = "./modules/s3"
  # Already v6-compatible from Phase 1
}
```

## Alternative: Separate Terraform Projects

If you MUST run v5 and v6 simultaneously:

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

Share data between them:
```hcl
# In v6 project
data "terraform_remote_state" "v5_infra" {
  backend = "s3"  # or local, etc.
  config = {
    bucket = "my-terraform-state"
    key    = "v5-infra/terraform.tfstate"
  }
}

# Use outputs from v5
resource "aws_security_group_rule" "example" {
  source_security_group_id = data.terraform_remote_state.v5_infra.outputs.sg_id
}
```

## Key AWS Provider v6 Changes

1. **Region is required**: Add explicit `region` to provider configuration
2. **Default tags changes**: Behavior around default tags may differ
3. **Resource attribute changes**: Some resource attributes renamed/deprecated
4. **Data source changes**: Check data source attribute changes

## Testing Strategy

1. **Review the upgrade guide**: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/guides/version-6-upgrade
2. **Use `terraform plan`**: Compare plans before and after code changes
3. **Test in non-prod first**: Verify migration in dev/staging environments
4. **Module by module**: Update and test one module at a time

## Current Status

Your setup has:
- ❌ Two provider aliases with commented version constraints in providers block
- ✅ Module structure with separate aws5/aws6 modules
- ⚠️  Version constraints in wrong place (providers block vs terraform block)

Next steps: Choose Strategy 1 (gradual) or Strategy 2 (separate projects).
