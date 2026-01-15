# Test repo to play with aws provider ver 5 and 6 coexisting in modules

## Version argument

`version`
The `version` argument in provider configurations is deprecated, and Terraform will remove it in a future version. Instead, declare provider version constraints in the terraform block's required_providers block.

[deprecated](https://developer.hashicorp.com/terraform/language/block/provider#version)

## Sources

- [Manage Terraform provider upgrades](https://developer.hashicorp.com/validated-patterns/terraform/upgrade-terraform-provider)
- [Best Practices for Provider Versions](https://developer.hashicorp.com/terraform/language/providers/requirements#best-practices-for-provider-versions)
- [provider block reference](https://developer.hashicorp.com/terraform/language/block/provider)
- [Using an alternate provider configuration in a child module](https://developer.hashicorp.com/terraform/language/block/provider#using-an-alternate-provider-configuration-in-a-child-module)
- [Providers Within Modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers)
- [Using multiple provider version in terraform](https://stackoverflow.com/questions/71865964/using-multiple-provider-version-in-terraform)
- [Multiple provider versions with Terraform](https://stackoverflow.com/questions/61774501/multiple-provider-versions-with-terraform)

*Best hack?*

- [Multiple provider versions with Terraform](https://stackoverflow.com/questions/61774501/multiple-provider-versions-with-terraform) \
  Download plugin zip, rename aws plugin to aws6, and use it as aws6, serve it using [private provider registry](https://hugomartins.io/essays/2021/01/build-a-terraform-private-registry/)
