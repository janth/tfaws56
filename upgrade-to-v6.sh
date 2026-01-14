#!/bin/bash
# AWS Provider v5 to v6 Upgrade Script

set -e

echo "=== AWS Provider v5 to v6 Upgrade ==="
echo ""

# Step 1: Verify current state
echo "Step 1: Verifying current v5 configuration..."
terraform plan -out=v5.tfplan
echo "✓ v5 plan saved"
echo ""

# Step 2: Backup
echo "Step 2: Creating backup..."
cp -r .terraform .terraform.backup
cp .terraform.lock.hcl .terraform.lock.hcl.backup
echo "✓ Backup created"
echo ""

# Step 3: Update version constraint
echo "Step 3: Updating provider version to v6..."
sed -i.bak 's/version.*=.*"~> 5.100"/version = "~> 6.28"/' main.tf
sed -i.bak 's/version.*=.*"~> 5.100"/version = "~> 6.28"/' modules/aws5/main.tf
echo "✓ Version constraints updated"
echo ""

# Step 4: Reinitialize
echo "Step 4: Running terraform init -upgrade..."
terraform init -upgrade
echo "✓ Provider upgraded"
echo ""

# Step 5: Validate
echo "Step 5: Validating configuration..."
terraform validate
echo "✓ Configuration valid"
echo ""

# Step 6: Plan with v6
echo "Step 6: Generating v6 plan..."
terraform plan -out=v6.tfplan
echo "✓ v6 plan generated"
echo ""

echo "=== Upgrade Complete ==="
echo ""
echo "Next steps:"
echo "1. Review the v6 plan carefully"
echo "2. If acceptable, run: terraform apply v6.tfplan"
echo "3. If there are issues, restore backup:"
echo "   rm -rf .terraform .terraform.lock.hcl"
echo "   mv .terraform.backup .terraform"
echo "   mv .terraform.lock.hcl.backup .terraform.lock.hcl"
echo "   git checkout main.tf modules/aws5/main.tf"
