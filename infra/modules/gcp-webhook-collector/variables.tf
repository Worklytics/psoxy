variable "gcp_project" {
  type = object({
    project_id = string
    number     = number
  })
  description = "GCP project hosting this Psoxy instance. project_id and number must refer to the same project (same fields as data.google_project); pass from parent (eg module.psoxy.gcp_project) to avoid data.google_project lookups in each connector instance."
}

variable "tf_runner_iam_principal" {
  description = "The IAM principal (e.g., 'user:alice@example.com' or 'serviceAccount:terraform@project.iam.gserviceaccount.com') that Terraform is running as, used for granting necessary permissions to provision Cloud Functions."
  type        = string

  validation {
    condition     = can(regex("^(user:|serviceAccount:|group:|domain:).*", var.tf_runner_iam_principal))
    error_message = "The tf_runner_iam_principal value should be a valid IAM principal (e.g., 'user:alice@example.com' or 'serviceAccount:terraform@project.iam.gserviceaccount.com')."
  }
}

variable "region" {
  type        = string
  description = "region into which to deploy function"
  default     = "us-central1"
}

variable "environment_id_prefix" {
  type        = string
  description = "A prefix to give to all resources created/consumed by this module."
  default     = "psoxy-"
}


variable "instance_id" {
  type        = string
  description = "kind of source (eg, 'gmail', 'google-chat', etc)"
}

variable "config_parameter_prefix" {
  type        = string
  description = "Prefix for psoxy config parameters"
  default     = null
}

# Both service_account_id and email are required even though either could be derived from the
# other (with project_id). Passing both avoids coupling this module to GCP resource-name formats.
variable "service_account" {
  type = object({
    service_account_id = string
    email              = string
  })
  description = "Service account the Cloud Function runs as: long-form resource id and email."

  validation {
    condition     = can(regex("^[a-zA-Z0-9-]+@[a-zA-Z0-9-]+\\.iam\\.gserviceaccount\\.com$", var.service_account.email))
    error_message = "service_account.email must be a valid GCP service account email (e.g. my-sa@my-project.iam.gserviceaccount.com)."
  }

  validation {
    condition     = can(regex("^projects/[^/]+/serviceAccounts/[^/]+$", var.service_account.service_account_id))
    error_message = "service_account.service_account_id must be a long-form resource name (projects/{project}/serviceAccounts/{email})."
  }

  validation {
    condition     = endswith(var.service_account.service_account_id, "/${var.service_account.email}")
    error_message = "service_account.service_account_id must end with /{email} matching service_account.email."
  }
}

variable "secret_bindings" {
  type = map(object({
    secret_id      = string # NOT the full resource ID; just the secret_id within GCP project
    version_number = string # could be 'latest'
  }))
  description = "map of Secret Manager Secrets to expose to cloud function by ENV_VAR_NAME"
  default     = {}
}

variable "artifacts_bucket_name" {
  type        = string
  description = "Name of the bucket where artifacts are stored"
}

variable "deployment_bundle_object_name" {
  type        = string
  description = "Name of the object containing the deployment bundle"
}

variable "artifact_repository_id" {
  type        = string
  description = "(NOTE: it will be available since 0.5 psoxy version) ID of the artifact repository"
  default     = null
}

variable "path_to_repo_root" {
  type        = string
  description = "the path where your psoxy repo resides"
  default     = "../../.."
}

variable "environment_variables" {
  type        = map(string)
  description = "Non-sensitive values to add to functions environment variables"
  default     = {}

  validation {
    condition     = !contains(keys(var.environment_variables), "CLIENT_IP_X_FORWARDED_FOR_OFFSET")
    error_message = "CLIENT_IP_X_FORWARDED_FOR_OFFSET cannot be set via environment_variables; use client_ip_x_forwarded_for_offset instead."
  }
}

variable "source_kind" {
  type        = string
  description = "kind of source to which you're connecting"
  default     = "unknown"
}

variable "invoker_sa_emails" {
  type        = list(string)
  description = "emails of GCP service accounts to allow to invoke this proxy instance via HTTP"
  default     = []
}

variable "webhook_batch_invoker_sa_email" {
  type        = string
  description = "email of the service account that will invoke the batch processing function"
  default     = null
}

variable "available_memory_mb" {
  type        = number
  description = "Memory (in MB), available to the function. Default value is 1024. Possible values include 128, 256, 512, 1024, etc."
  default     = 1024
}

variable "instance_concurrency" {
  type        = number
  description = "Max concurrent requests per instance. Default 5 is suitable for I/O-bound proxy workloads."
  default     = 5

  validation {
    condition     = var.instance_concurrency >= 1 && var.instance_concurrency <= 1000
    error_message = "instance_concurrency must be between 1 and 1000."
  }
}

variable "gcp_principals_authorized_to_test" {
  type        = list(string)
  description = "list of GCP principals authorized to test this deployment - eg 'user:alice@acme.com', 'group:devs@acme.com'; if omitted, up to you to configure necessary perms for people to test if desired."
  default     = []
}

variable "side_output_original" {
  type = object({
    bucket          = optional(string, null),     # if omitted, a bucket will be created
    allowed_readers = optional(list(string), []), # a list of GCP principals that should be allowed to read the bucket
  })
  description = "**ALPHA** Defines a side output from the instance for original data, as it was received from API."
  default     = null
}

variable "side_output_sanitized" {
  type = object({
    bucket          = optional(string, null),     # if omitted, a bucket will be created
    allowed_readers = optional(list(string), []), # a list of GCP principals that should be allowed to read the bucket
  })
  description = "**ALPHA** Defines a side output from the instance for sanitized data."
  default     = null
}

variable "bucket_write_role_id" {
  type        = string
  description = "The id of role to grant on bucket to enable writes. REQUIRED if configuring `side_output`"
  default     = null
}


variable "todos_as_local_files" {
  type        = bool
  description = "whether to render TODOs as flat files"
  default     = true
}


# examples:
# `gcp-kms:projects/{project}/locations/{location}/keyRings/{keyRing}/cryptoKeys/{key}/cryptoKeyVersions/{version}`
# `base64:BASE64_ENCODED_PUBLIC_KEY` - must be RSA public key in base64 format
variable "webhook_auth_public_keys" {
  type        = list(string)
  description = "list of public keys to use for verifying webhook signatures; if empty, no signature verification will be performed. see docs for schema"
  default     = []
}

variable "provision_auth_key" {
  type = object({
    rotation_days = optional(number, null)                         # null means no rotation; if > 0, will rotate every N days
    key_spec      = optional(string, "RSA_SIGN_PKCS1_3072_SHA256") # see https://cloud.google.com/kms/docs/reference/rest/v1/CryptoKeyVersionAlgorithm ; new keys default to RSA-3072. Existing key versions are not replaced.
  })
  description = "if provided, will module will provision a public-private key pair for authenticating webhooks and signing payloads for integrity checks. the id of the key pair will be exposed as an output, and the public-key configured as accepted auth key in the lambda"
  default     = null

  validation {
    condition = (
      var.provision_auth_key == null ? true :
      var.provision_auth_key.rotation_days == null ? true :
      var.provision_auth_key.rotation_days > 0
    )
    error_message = "If `provision_auth_key` is provided, `rotation_days` must be a positive number or null."
  }
}

variable "key_ring_id" {
  type        = string
  description = "id of KMS key ring on which to provision any required KMS keys; REQUIRED if `provision_auth_key` is provided"
  default     = null

  validation {
    condition = (
      var.key_ring_id == null || can(regex("^projects/[^/]+/locations/[^/]+/keyRings/[^/]+$", var.key_ring_id))
    )
    error_message = "If `key_ring_id` is provided, it must be a valid long-form KMS key ring ID (matching `^projects/[^/]+/locations/[^/]+/keyRings/[^/]+$`)."
  }
}


variable "http_methods" {
  type        = list(string)
  description = "HTTP methods to expose; NOTE: 'OPTIONS' is always added to this list, so you don't need to include it; if you want to allow all methods, use ['*']"
  default     = ["POST"]
}


variable "secret_replica_locations" {
  type        = list(string)
  description = "list of locations to replicate secrets to. See https://cloud.google.com/secret-manager/docs/locations"
  default = [
    "us-central1",
    "us-west1"
  ]
}

variable "allow_origins" {
  type        = list(string)
  description = "list of origins to allow for CORS, eg 'https://my-app.com'; if you want to allow all origins, use ['*'] (the default)"
  default     = ["*"]
}

variable "rules_file" {
  type        = string
  description = "Path to the file containing the rules for the webhook collector"
}

variable "oidc_token_verifier_role_id" {
  type        = string
  description = "Role to grant on crypto key(s) used to sign OIDC tokens (used to authenticate requests to webhook collectors). Only provisioned if support_webhook_collectors is true."
}

variable "batch_processing_frequency_minutes" {
  type        = number
  description = "Frequency (in minutes) at which to batch process webhooks"
  default     = 5

  validation {
    condition = (
      var.batch_processing_frequency_minutes >= 1 && var.batch_processing_frequency_minutes <= 30
    )
    error_message = "`batch_processing_frequency_minutes` must be between 1 and 30."
  }
}

variable "example_payload" {
  type        = string
  description = "Example payload content to use for testing; if provided, will be used in the test script."
  default     = null
}

variable "example_identity" {
  type        = string
  description = "Example identity to use for testing; if provided, will be used in the test script."
  default     = null
}

variable "output_path_prefix" {
  type        = string
  description = "optional path prefix to prepend to webhook output files in the bucket (e.g., 'events_', 'webhooks/')"
  default     = ""
}


variable "todo_step" {
  type        = number
  description = "of all todos, where does this one logically fall in sequence"
  default     = 1
}

variable "vpc_config" {
  type = object({
    network              = optional(string)
    subnet               = optional(string)
    serverless_connector = optional(string) # TODO 0.7.x: remove; deprecated
  })
  description = "VPC configuration for the Cloud Run function."
  default     = null
}

variable "enable_versioning" {
  type        = bool
  description = "Enable object versioning for the webhook output buckets"
  default     = false
}

variable "bucket_access_logs_destination" {
  description = "The name of the GCS bucket to route access logs to for all buckets managed by this module"
  type        = string
  default     = null
}

variable "builder_sa_id" {
  description = "The fully-qualified ID of the custom builder service account used to build the Cloud Function."
  type        = string
}

variable "client_ip_x_forwarded_for_offset" {
  type        = number
  description = <<-EOT
    Negative offset from the end of X-Forwarded-For for the optional IP allowlist. -1 is the last address. This module does not interpret how proxies in front of the function append that header; pass the offset that matches the deployment. Sets CLIENT_IP_X_FORWARDED_FOR_OFFSET.

    Null (default) with an allowlist uses -1. A future release will require an explicit offset whenever an allowlist is set.

    X-Forwarded-For can be spoofed in whole or in part. IP allowlisting is optional and only increases attack complexity. Do not rely on it for authentication. Authenticate and authorize with a reliable scheme, such as GCP IAM, OIDC or JWT signatures, or mTLS. This collector grants roles/run.invoker to allUsers and authenticates webhooks by verifying a JWT signature.

    CLIENT_IP_X_FORWARDED_FOR_OFFSET is reserved. Set it with this variable, not environment_variables.
  EOT
  default     = null
  nullable    = true
}

variable "allowed_webhook_ip_blocks" {
  description = <<-EOT
    IPs or CIDR blocks allowed to send webhooks at the application layer.
    Use null (default) for no restriction in configuration (all IPs allowed). If set, the list must contain at least one value.
  EOT
  type        = list(string)
  nullable    = true
  default     = null

  validation {
    condition     = var.allowed_webhook_ip_blocks == null || try(length(var.allowed_webhook_ip_blocks) > 0, false)
    error_message = "allowed_webhook_ip_blocks must be null (allow all) or a non-empty list; an empty list is invalid."
  }
}

variable "remote_resource_bucket" {
  type        = string
  description = "**beta** Name of the bucket from which to load remote resources (rules, NLP models, etc.)."
  default     = null
}

variable "remote_resource_instance_path" {
  type        = string
  description = "**beta** Path prefix within remote_resource_bucket for instance-specific resources. Used to scope IAM grants."
  default     = null
}

variable "remote_resource_shared_path" {
  type        = string
  description = "**beta** Path prefix within remote_resource_bucket for shared resources (NLP models, etc.). Used to scope IAM grants."
  default     = null
}
