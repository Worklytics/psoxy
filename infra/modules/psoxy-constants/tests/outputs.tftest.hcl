# Tests for psoxy-constants. The module has no providers or resources, so `plan` evaluates every output.
#
# Backwards compatibility: customers grant IAM from these outputs, so existing outputs must not be removed
# and their values must not change within a minor series; add new outputs instead. The baselines below are
# the v0.7.4 values. Changing one is a breaking change: call it out in CHANGELOG.md.

run "existing_outputs_still_exist" {
  command = plan

  assert {
    # referencing an output that no longer exists fails this test
    condition = alltrue([for o in [
      output.aws_least_privileged_policy,
      output.required_aws_managed_policies_to_consume_msft_365_source,
      output.required_aws_managed_policies_to_provision_host,
      output.required_aws_roles_to_provision_host,
      output.required_azuread_roles_to_provision_msft_365_source,
      output.required_gcp_apis_to_host,
      output.required_gcp_apis_to_provision_google_workspace_source,
      output.required_gcp_apis_to_provision_google_workspace_source_with_wif,
      output.required_gcp_permissions_to_host,
      output.required_gcp_permissions_to_provision_google_workspace_source,
      output.required_gcp_permissions_to_provision_google_workspace_source_base,
      output.required_gcp_permissions_to_provision_google_workspace_source_with_wif,
      output.required_gcp_permissions_to_use_external_api_alb,
      output.required_gcp_perms_to_provision_host,
      output.required_gcp_roles_to_provision_google_workspace_source,
      output.required_gcp_roles_to_provision_google_workspace_source_with_sa_keys,
      output.required_gcp_roles_to_provision_google_workspace_source_with_wif,
      output.required_gcp_roles_to_provision_host,
      output.required_gcp_roles_to_use_external_api_alb,
      output.required_gcp_roles_to_use_vpc,
    ] : o != null])
    error_message = "A psoxy-constants output was removed; that breaks callers. Add new outputs instead."
  }
}

run "gcp_host_requirements_unchanged" {
  command = plan

  assert {
    # v0.7.4 roles must all still be there; roles may only be added (0.7.5 adds roles/iam.serviceAccountUser).
    condition = length(setsubtract(toset([
      "roles/artifactregistry.editor",
      "roles/cloudfunctions.developer",
      "roles/cloudscheduler.admin",
      "roles/compute.viewer",
      "roles/iam.roleAdmin",
      "roles/iam.serviceAccountAdmin",
      "roles/pubsub.admin",
      "roles/resourcemanager.projectIamAdmin",
      "roles/run.admin",
      "roles/secretmanager.admin",
      "roles/serviceusage.serviceUsageAdmin",
      "roles/storage.admin",
    ]), keys(output.required_gcp_roles_to_provision_host))) == 0
    error_message = "required_gcp_roles_to_provision_host dropped a role it had in v0.7.4; that is a breaking change for callers granting these roles."
  }

  assert {
    condition     = contains(keys(output.required_gcp_roles_to_provision_host), "roles/iam.serviceAccountUser")
    error_message = "required_gcp_roles_to_provision_host must grant iam.serviceAccounts.actAs (roles/iam.serviceAccountUser) to deploy functions running as the proxy's service accounts."
  }

  assert {
    condition = toset(output.required_gcp_perms_to_provision_host) == toset([
      "artifactregistry.locations.get",
      "artifactregistry.repositories.create",
      "artifactregistry.repositories.get",
      "artifactregistry.repositories.list",
      "artifactregistry.repositories.update",
      "cloudfunctions.functions.create",
      "cloudfunctions.functions.delete",
      "cloudfunctions.functions.get",
      "cloudfunctions.functions.list",
      "cloudfunctions.functions.setIamPolicy",
      "cloudfunctions.functions.update",
      "cloudfunctions.locations.list",
      "cloudfunctions.operations.get",
      "cloudscheduler.jobs.create",
      "cloudscheduler.jobs.get",
      "cloudscheduler.jobs.list",
      "compute.projects.get",
      "compute.zones.get",
      "compute.zones.list",
      "iam.roles.create",
      "iam.roles.delete",
      "iam.roles.get",
      "iam.roles.list",
      "iam.roles.undelete",
      "iam.roles.update",
      "iam.serviceAccounts.actAs",
      "iam.serviceAccounts.create",
      "iam.serviceAccounts.delete",
      "iam.serviceAccounts.get",
      "iam.serviceAccounts.getIamPolicy",
      "iam.serviceAccounts.list",
      "iam.serviceAccounts.setIamPolicy",
      "iam.serviceAccounts.update",
      "pubsub.subscriptions.create",
      "pubsub.subscriptions.get",
      "pubsub.subscriptions.list",
      "pubsub.topics.create",
      "pubsub.topics.get",
      "pubsub.topics.list",
      "resourcemanager.projects.get",
      "resourcemanager.projects.getIamPolicy",
      "resourcemanager.projects.setIamPolicy",
      "run.locations.list",
      "run.operations.get",
      "run.services.get",
      "run.services.getIamPolicy",
      "run.services.list",
      "run.services.setIamPolicy",
      "run.services.update",
      "secretmanager.secrets.create",
      "secretmanager.secrets.delete",
      "secretmanager.secrets.get",
      "secretmanager.secrets.getIamPolicy",
      "secretmanager.secrets.list",
      "secretmanager.secrets.setIamPolicy",
      "secretmanager.secrets.update",
      "serviceusage.services.enable",
      "serviceusage.services.get",
      "serviceusage.services.list",
      "storage.buckets.create",
      "storage.buckets.delete",
      "storage.buckets.get",
      "storage.buckets.getIamPolicy",
      "storage.buckets.list",
      "storage.buckets.setIamPolicy",
      "storage.buckets.update",
    ])
    error_message = "required_gcp_perms_to_provision_host changed vs v0.7.4; that is a breaking change for callers building custom roles from it."
  }
}

run "gcp_feature_groups_consistent" {
  command = plan

  # host = core + Pub/Sub/Cloud Scheduler bundled in for backwards compatibility
  assert {
    condition     = setsubtract(keys(output.required_gcp_roles_to_provision_host), keys(output.required_gcp_roles_to_provision_host_core)) == toset(["roles/cloudscheduler.admin", "roles/pubsub.admin"])
    error_message = "required_gcp_roles_to_provision_host should be exactly core plus Pub/Sub and Cloud Scheduler admin."
  }

  assert {
    condition     = length(setintersection(keys(output.required_gcp_roles_to_provision_host_core), setunion(keys(output.required_gcp_roles_to_provision_webhook_collectors), keys(output.required_gcp_roles_to_provision_webhook_auth_keys), keys(output.required_gcp_roles_to_use_async_api)))) == 0
    error_message = "Feature-specific role groups should not repeat core roles."
  }

  assert {
    condition     = toset(keys(output.required_gcp_roles_to_provision_webhook_collectors)) == toset(["roles/cloudscheduler.admin", "roles/pubsub.admin"])
    error_message = "Webhook collectors need Pub/Sub and Cloud Scheduler admin (gcp-webhook-collector creates topics and a scheduler job)."
  }

  assert {
    condition     = toset(keys(output.required_gcp_roles_to_provision_webhook_auth_keys)) == toset(["roles/cloudkms.admin"])
    error_message = "Managed webhook signing keys (provision_auth_key) need Cloud KMS admin."
  }

  # creating a subscription on a topic needs attachSubscription; custom roles without it fail on first apply
  assert {
    condition     = contains(output.required_gcp_permissions_to_provision_webhook_collectors, "pubsub.topics.attachSubscription") && contains(output.required_gcp_permissions_to_use_async_api, "pubsub.topics.attachSubscription")
    error_message = "Pub/Sub permission groups must include pubsub.topics.attachSubscription."
  }

  assert {
    condition     = toset(keys(output.required_gcp_roles_to_use_async_api)) == toset(["roles/pubsub.admin"])
    error_message = "Async API mode needs Pub/Sub admin (gcp-proxy-api creates an output topic and subscription)."
  }

  # core perms + feature perms must cover everything host perms did
  assert {
    condition     = length(setsubtract(output.required_gcp_perms_to_provision_host, concat(output.required_gcp_perms_to_provision_host_core, output.required_gcp_permissions_to_provision_webhook_collectors))) == 0
    error_message = "Every permission in required_gcp_perms_to_provision_host should be in core or the webhook collector permissions."
  }

  assert {
    condition     = length(setintersection(output.required_gcp_perms_to_provision_host_core, concat(output.required_gcp_permissions_to_provision_webhook_collectors, output.required_gcp_permissions_to_provision_webhook_auth_keys, output.required_gcp_permissions_to_use_async_api))) == 0
    error_message = "Core permissions should not include webhook collector or async API permissions."
  }
}

run "gcp_values_well_formed" {
  command = plan

  assert {
    condition = alltrue(flatten([for perms in [
      output.required_gcp_permissions_to_host,
      output.required_gcp_permissions_to_provision_google_workspace_source,
      output.required_gcp_permissions_to_provision_google_workspace_source_base,
      output.required_gcp_permissions_to_provision_google_workspace_source_with_wif,
      output.required_gcp_permissions_to_use_external_api_alb,
      output.required_gcp_perms_to_provision_host,
      output.required_gcp_perms_to_provision_host_core,
      output.required_gcp_permissions_to_provision_webhook_collectors,
      output.required_gcp_permissions_to_use_async_api,
      output.required_gcp_permissions_to_provision_webhook_auth_keys,
    ] : [for p in perms : can(regex("^[a-z][a-zA-Z0-9]*(\\.[a-zA-Z0-9]+){2,}$", p))]]))
    error_message = "GCP permission IDs must look like service.resource.verb."
  }

  assert {
    condition = alltrue([for perms in [
      output.required_gcp_permissions_to_host,
      output.required_gcp_permissions_to_provision_google_workspace_source,
      output.required_gcp_permissions_to_provision_google_workspace_source_base,
      output.required_gcp_permissions_to_provision_google_workspace_source_with_wif,
      output.required_gcp_permissions_to_use_external_api_alb,
      output.required_gcp_perms_to_provision_host,
      output.required_gcp_perms_to_provision_host_core,
      output.required_gcp_permissions_to_provision_webhook_collectors,
      output.required_gcp_permissions_to_use_async_api,
      output.required_gcp_permissions_to_provision_webhook_auth_keys,
    ] : length(perms) == length(distinct(perms))])
    error_message = "A GCP permission list contains duplicates."
  }

  assert {
    condition = alltrue(flatten([for roles in [
      output.required_gcp_roles_to_provision_google_workspace_source,
      output.required_gcp_roles_to_provision_google_workspace_source_with_sa_keys,
      output.required_gcp_roles_to_provision_google_workspace_source_with_wif,
      output.required_gcp_roles_to_provision_host,
      output.required_gcp_roles_to_use_external_api_alb,
      output.required_gcp_roles_to_use_vpc,
      output.required_gcp_roles_to_provision_host_core,
      output.required_gcp_roles_to_provision_webhook_collectors,
      output.required_gcp_roles_to_use_async_api,
      output.required_gcp_roles_to_provision_webhook_auth_keys,
    ] : [for id, r in roles : can(regex("^roles/[a-zA-Z0-9]+\\.[a-zA-Z0-9]+$", id)) && try(r.display_name, "") != "" && can(regex("^https://(docs\\.)?cloud\\.google\\.com/", try(r.description_url, "")))]]))
    error_message = "GCP roles must be roles/service.role with a display_name and a (docs.)cloud.google.com description_url."
  }
}
