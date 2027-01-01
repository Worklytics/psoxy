# psoxy-constants

Provider-less module that defines a bunch of constants that you might need to provision Psoxy, or
bootstrap stuff needed for provisioning.

## Checking permission IDs

`tools/gcp/check-gcp-iam-permissions.sh` reads the GCP permission outputs from this module and checks each ID with `gcloud iam list-testable-permissions`. Those are the permissions Google allows in a custom role. CI runs that check in `.github/workflows/ci-gcp-iam-permissions.yaml`.

`tools/gcp/check-gcp-iam-role-coverage.sh` checks that each role output grants the permissions in its matching permissions output (e.g. `required_gcp_roles_to_provision_host` covers `required_gcp_perms_to_provision_host`), using `gcloud iam roles describe`, so granting the roles and granting a custom role built from the permissions both work. Feature groups (webhook, async, ALB) are checked together with the host core roles they are added to. The same CI workflow runs it.

## Usage

Use this to bootstrap roles that a service account needs to provision Psoxy in GCP:


### Grant Roles to a GCP service account

```hcl
module "psoxy_constants" {
  source = "git::https://github.com/worklytics/psoxy//infra/modules/psoxy-constants?ref=v0.4.27"
}

resource "google_project_iam_member" "perms" {
    for_each = module.psoxy_constants.required_gcp_roles_to_provision_host

    # pick one of these options for member
    member  = "serviceAccount:{{YOUR_SERVICE_ACCOUNT_EMAIL_ADDRESS}}}"
    # member = "user:{{YOUR_GCP_USER_EMAIL_ADDRESS}}"
    # member = "group:{{YOUR_GCP_GROUP_EMAIL_ADDRESS}}"
    project = "{{YOUR_GCP_PROJECT_ID}}"
    role    = each.key
}
```

`required_gcp_roles_to_provision_host` also includes Pub/Sub Admin and Cloud Scheduler Admin, kept for backwards compatibility although only webhook collectors and async API mode need them. To grant only what you use, start from `required_gcp_roles_to_provision_host_core` and merge in feature-specific groups: `required_gcp_roles_to_provision_webhook_collectors` (Pub/Sub, Cloud Scheduler) if you configure webhook collectors, `required_gcp_roles_to_provision_webhook_auth_keys` (Cloud KMS Admin) only if any collector sets `provision_auth_key` (you can grant it on a supplied `kms_key_ring` instead of the project; not needed if collectors only accept supplied `webhook_auth_public_keys`), `required_gcp_roles_to_use_async_api` (Pub/Sub) if any API connector uses async processing, plus `required_gcp_roles_to_use_vpc` and `required_gcp_roles_to_use_external_api_alb` if applicable. For example, `for_each = merge(module.psoxy_constants.required_gcp_roles_to_provision_host_core, module.psoxy_constants.required_gcp_roles_to_provision_webhook_collectors)`. Each roles output has a matching permissions output for custom roles.

Existing outputs must not be removed or change value within a release series; add new outputs instead. `tests/outputs.tftest.hcl` enforces this (`terraform init && terraform test`).

### Grant optional roles for external Application Load Balancer (GCP)

When `external_api_alb` is set on `gcp-host` (not for BYO `api_connector_external_lb_host`):

```hcl
resource "google_project_iam_member" "external_api_alb" {
  for_each = module.psoxy_constants.required_gcp_roles_to_use_external_api_alb

  member  = "serviceAccount:{{YOUR_SERVICE_ACCOUNT_EMAIL_ADDRESS}}"
  project = "{{YOUR_GCP_PROJECT_ID}}"
  role    = each.key
}
```

### Attach min set of AWS-Managed Policies to an AWS IAM Role for Provisioning

equivalent of https://docs.worklytics.co/psoxy/aws/getting-started#prerequisites step 2

```hcl
module "psoxy_constants" {
  source = "git::https://github.com/worklytics/psoxy//infra/modules/psoxy-constants?ref=v0.4.61"
}

resource "aws_iam_role_policy_attachment" "roles_for_psoxy_deploy_to_github_actions" {
    for_each = module.psoxy_constants.required_aws_roles_to_provision_host

    role       = "{{NAME_OF_YOUR_AWS_ROLE}}"
    policy_arn = each.key
}
```

### Create a Least-Privileged AWS IAM Role for Provisioning

equivalent of https://docs.worklytics.co/psoxy/aws/getting-started#prerequisites step 2

```hcl
module "psoxy_constants" {
  source = "git::https://github.com/worklytics/psoxy//infra/modules/psoxy-constants?ref=v0.4.61"
}

resource "aws_iam_policy" "min_provisioner_policy" {
    name   = "PsoxyMinProvisioner"
    policy = module.psoxy_constants.aws_least_privileged_policy
}

resource "aws_iam_role_policy_attachment" "min_provisioner_policy" {
    policy_arn         = aws_iam_policy.min_provisioner_policy.arn
    role               = "{{NAME_OF_YOUR_AWS_PROVISIONER_ROLE}}"
}
```

