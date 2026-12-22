# OCI Landing Zone - Terraform

Provisions the base tenancy foundation for the lab tenant: compartments, IAM groups and policies, tag namespace.
Design and naming: [docs/landing-zone.md](../../../docs/landing-zone.md).

## What gets created

- **Compartments**: root (enclosing), security, network, labs (+ compute, database, sandbox), demo
- **IAM groups**: admins, network-admins, security-admins, labs-admins, readonly
- **IAM policies**: per group and compartment
- **Tag namespace and tags**: `tns-<org>-labs` with project, env, stack, owner, managed

## Usage

```bash
cd terraform/envs/landing-zone
cp terraform.tfvars.example terraform.tfvars   # git-ignored, fill in tenancy values
terraform init
terraform plan
terraform apply
terraform output compartment_ids               # needed by hub-network and site2site-vpn
```
