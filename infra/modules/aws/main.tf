# setup AWS project to host Psoxy instances

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}


locals {
  api_function_name_prefix = coalesce(var.api_function_name_prefix, "${lower(var.deployment_id)}-")

  # IAM role names are limited to 64 characters; SanitizedDataAccessor is 21 chars.
  sanitized_data_accessor_role_deployment_id = substr(var.deployment_id, 0, 43)

  caller_and_test_aws_arns = distinct(concat(var.caller_aws_arns, var.test_aws_principal_arns))

  aws_caller_statements = [
    for arn in local.caller_and_test_aws_arns :
    merge({
      Action : "sts:AssumeRole"
      Effect : "Allow"
      Principal : {
        "AWS" : arn
      }
      }, var.allowed_data_access_ip_blocks != null ? {
      Condition : {
        "ForAnyValue:IpAddress" : {
          "aws:SourceIp" : var.allowed_data_access_ip_blocks
        }
      }
    } : {})
  ]

  gcp_service_account_caller_statements = [
    for id in var.caller_gcp_service_account_ids :
    {
      Action : "sts:AssumeRoleWithWebIdentity",
      Effect : "Allow",
      Principal : {
        "Federated" : "accounts.google.com"
      },
      Condition : merge({
        "StringEquals" : {
          "accounts.google.com:aud" : id
        }
        }, var.allowed_data_access_ip_blocks != null ? {
        "ForAnyValue:IpAddress" : {
          "aws:SourceIp" : var.allowed_data_access_ip_blocks
        }
      } : {})
    }
  ]

  webhook_aws_caller_statements = [
    for arn in local.caller_and_test_aws_arns :
    merge({
      Action : "sts:AssumeRole"
      Effect : "Allow"
      Principal : {
        "AWS" : arn
      }
      }, var.allowed_webhook_ip_blocks != null ? {
      Condition : {
        "ForAnyValue:IpAddress" : {
          "aws:SourceIp" : var.allowed_webhook_ip_blocks
        }
      }
    } : {})
  ]
}

# NOTE: region used to be passed in as a variable; put it MUST match the region in which the lambda
# is provisioned, and that's implicit in the provider - so we should just infer from the provider
data "aws_region" "current" {}


# role that Worklytics user will use to call the API
resource "aws_iam_role" "api-caller" {
  name                 = "${local.sanitized_data_accessor_role_deployment_id}SanitizedDataAccessor"
  description          = "role for AWS principals that may access sanitized data via proxy, either by reading from -sanitized buckets or invoking instances"
  permissions_boundary = var.iam_roles_permissions_boundary

  # who can assume this role
  assume_role_policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : concat(
      [
        {
          Sid : "" # default value; if omit, Terraform seems change back to `null` in subsequent applies
          Action : "sts:AssumeRole",
          Effect : "Allow",
          Principal : {
            "Service" : "lambda.amazonaws.com"
          },
        },
      ],
      local.aws_caller_statements,
      local.gcp_service_account_caller_statements
    )
  })

  lifecycle {
    ignore_changes = [
      name, # TODO: drop in 1.0; existing deployments retain legacy *Caller role name until then
      tags
    ]
  }
}

resource "aws_iam_role" "webhook-test-caller" {
  count       = var.enable_webhook_testing ? 1 : 0
  name        = "${var.deployment_id}WebhookTestCaller"
  description = "role that may be assumed to make test calls to webhook-collector-mode instances"

  assume_role_policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : concat(
      [],
      local.webhook_aws_caller_statements
    )
  })

  permissions_boundary = var.iam_roles_permissions_boundary
}

# not really a 'password', but 'random_string' isn't "sensitive" by terraform, so
# is output to console
resource "random_password" "pseudonym_salt" {
  length  = 20
  special = true
}

# initial random salt to use; if you DON'T want this in your Terraform state, create a new version
# via some other means (eg, directly in GCP console). this should be done BEFORE your psoxy
# instance pseudonymizes anything; if salt is changed later, pseudonymization output will differ so
# previously pseudonymized data will be inconsistent with data pseudonymized after the change.
#
# To be clear, possession of salt alone doesn't let someone reverse pseudonyms.


# not really a 'password', but 'random_string' isn't "sensitive" by terraform, so
# is output to console
#
# Fresh installs draw 44 characters from the default alphabet (letters, digits, and the
# default special set). That is more than 256 bits of entropy. The proxy derives an AES-256
# key from it with PBKDF2-HMAC-SHA256. `length` is characters, not bits.
# An existing install keeps the value already in state. Ignoring length and the character
# policy stops this change from regenerating a key that is already stored.
resource "random_password" "encryption_key" {
  length  = 44
  special = true

  lifecycle {
    ignore_changes = [
      length,
      special,
      override_special,
      lower,
      upper,
      numeric,
      min_lower,
      min_upper,
      min_numeric,
      min_special,
    ]
  }
}

module "psoxy_package" {
  source = "../psoxy-package"

  implementation         = "aws"
  path_to_psoxy_java     = "${var.psoxy_base_dir}java"
  deployment_bundle      = var.deployment_bundle
  deployment_bundle_hash = var.deployment_bundle_hash
  force_bundle           = var.force_bundle
}

locals {
  # determine if the JAR is local and should be uploaded directly from plan-time variables
  is_local_jar            = var.deployment_bundle == null || !startswith(coalesce(var.deployment_bundle, "unknown"), "s3://")
  should_provision_bucket = var.artifacts_bucket_name == null && (local.is_local_jar || var.enable_remote_resources)
  target_artifacts_bucket = var.artifacts_bucket_name != null ? var.artifacts_bucket_name : try(aws_s3_bucket.artifacts[0].bucket, null)
  should_upload_object    = local.is_local_jar && (var.artifacts_bucket_name != null || local.should_provision_bucket)
}

resource "aws_s3_bucket" "artifacts" {
  count = local.should_provision_bucket ? 1 : 0

  bucket_prefix = "${var.deployment_id}-artifacts-"

  lifecycle {
    ignore_changes = [
      tags
    ]
  }
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  count = local.should_provision_bucket ? 1 : 0

  bucket = aws_s3_bucket.artifacts[0].bucket

  block_public_acls       = true
  block_public_policy     = true
  restrict_public_buckets = true
  ignore_public_acls      = true
}

resource "aws_s3_object" "proxy_jar" {
  count = local.should_upload_object ? 1 : 0

  bucket      = local.target_artifacts_bucket
  key         = "${var.deployment_id}/${basename(module.psoxy_package.filename)}"
  source      = module.psoxy_package.path_to_deployment_jar
  source_hash = module.psoxy_package.deployment_package_hash == "unknown" ? null : module.psoxy_package.deployment_package_hash
}

resource "aws_apigatewayv2_api" "proxy_api" {
  count = var.use_api_gateway_v2 ? 1 : 0

  name          = "${var.deployment_id}-api"
  protocol_type = "HTTP"
  description   = "API to expose ${var.deployment_id} psoxy instances"
}

# must have a stage deployed
resource "aws_apigatewayv2_stage" "live" {
  count = var.use_api_gateway_v2 ? 1 : 0

  api_id      = aws_apigatewayv2_api.proxy_api[0].id
  name        = "live" # q: what name?
  auto_deploy = true
  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gatewayv2_log[0].arn
    format          = "$context.identity.sourceIp $context.identity.caller $context.identity.user [$context.requestTime] \"$context.httpMethod $context.path $context.protocol\" $context.status $context.responseLength $context.requestId $context.extendedRequestId $context.error.messageString $context.integrationErrorMessage"
  }
}

# TODO: it would maximize granularity of policy to push this into `aws-proxy-api` module, and
# do the statements based on configured list of http methods; but cost of that is policy + attachment
# for each instance, instead of one per deployment
resource "aws_iam_policy" "invoke_api" {
  count = var.use_api_gateway_v2 ? 1 : 0

  name_prefix = "${var.deployment_id}InvokeAPI"

  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Effect" : "Allow",
        "Action" : "execute-api:Invoke",
        "Resource" : "arn:aws:execute-api:*:${var.aws_account_id}:${aws_apigatewayv2_api.proxy_api[0].id}/*/GET/*",
      },
      {
        "Effect" : "Allow",
        "Action" : "execute-api:Invoke",
        "Resource" : "arn:aws:execute-api:*:${var.aws_account_id}:${aws_apigatewayv2_api.proxy_api[0].id}/*/HEAD/*",
      },
      {
        "Effect" : "Allow",
        "Action" : "execute-api:Invoke",
        "Resource" : "arn:aws:execute-api:*:${var.aws_account_id}:${aws_apigatewayv2_api.proxy_api[0].id}/*/POST/*",
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "invoke_api_policy_to_role" {
  count = var.use_api_gateway_v2 ? 1 : 0

  role       = aws_iam_role.api-caller.name
  policy_arn = aws_iam_policy.invoke_api[0].arn
}


resource "aws_cloudwatch_log_group" "api_gatewayv2_log" {
  count = var.use_api_gateway_v2 ? 1 : 0

  name              = aws_apigatewayv2_api.proxy_api[0].name
  retention_in_days = 7
  kms_key_id        = var.logs_kms_key_arn
}

## Begin Webhook Collector API Gateway

resource "aws_apigatewayv2_api" "webhook_collector_api" {
  count = var.provision_webhook_collection_infra ? 1 : 0

  name          = "${var.deployment_id}-webhook-collector-api"
  protocol_type = "HTTP"
  description   = "API to expose ${var.deployment_id} webhook collectors"

  # leverage AWS's native CORS support
  # alternatively, each webhook collector can implement its own CORS support (eg, handle OPTIONS requests)
  cors_configuration {
    allow_credentials = false # only 'Authorization' header is allowed explicitly below; JS clients must explicitly set 'Authorization' header and call fetch with credentials: 'omit' or leave unset
    allow_headers = [
      # if allow_origins == ['*'], we must set 'allow_credentials = false' and then set an explicit list here to allow 'Authorization' header through
      "Authorization",
      "Content-Type",
      "X-Requested-With",
      "X-Psoxy-Authorization",
      "User-Agent",
    ]
    allow_methods = [
      # "GET",  # JWKS ... so maybe this doesn't matter?? exposing JWKS to JS client would allow client to detect rotation of the key proactively
      "POST" # webhook themselves
    ]
    expose_headers = ["*"]
    allow_origins  = var.webhook_allow_origins
  }
}

# must have a stage deployed
resource "aws_apigatewayv2_stage" "webhook_collector" {
  count = var.provision_webhook_collection_infra ? 1 : 0

  api_id      = aws_apigatewayv2_api.webhook_collector_api[0].id
  name        = "webhook_collectors" # q: what name?
  auto_deploy = true
  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.webhook_collection_api_log[0].arn
    format          = "$context.identity.sourceIp $context.identity.caller $context.identity.user [$context.requestTime] \"$context.httpMethod $context.path $context.protocol\" $context.status $context.responseLength $context.requestId $context.extendedRequestId $context.error.messageString $context.integrationErrorMessage"
  }
}

resource "aws_cloudwatch_log_group" "webhook_collection_api_log" {
  count = var.provision_webhook_collection_infra ? 1 : 0

  name              = aws_apigatewayv2_api.webhook_collector_api[0].name
  retention_in_days = 7
  kms_key_id        = var.logs_kms_key_arn
}

# routes will be deployed in the 'aws-webhook-collector' module:
# - jwks (eg, `{instance-id}/.well-known/{proxy+}`) - auth == NONE; always
# - collect (eg, `{instance-id}/collect`) - auth == JWT; only when collection_enabled is true

## End Webhook Collector API Gateway


# install test tool, if it exists in expected location
module "test_tool" {
  count = var.install_test_tool ? 1 : 0

  source = "../psoxy-test-tool"

  path_to_tools = "${var.psoxy_base_dir}tools"
  # TODO: take version from somewhere else here; this isn't *necessary* the version if local build or remote artifact
  psoxy_version = module.psoxy_package.version
}

output "secrets" {
  sensitive = true
  value = {
    PSOXY_ENCRYPTION_KEY = {
      value               = sensitive(random_password.encryption_key.result),
      description         = "secret used to generate reversible pseudonyms, if any; rotate to render all existing ones irreversible"
      sensitive           = true
      value_managed_by_tf = true
    },
    PSOXY_SALT = {
      value               = sensitive(random_password.pseudonym_salt.result),
      description         = "Salt used to build pseudonyms."
      sensitive           = true
      value_managed_by_tf = true
    }
  }
}

output "api_caller_role_arn" {
  value = aws_iam_role.api-caller.arn
}

output "api_caller_role_name" {
  value = aws_iam_role.api-caller.name
}

output "deployment_package_hash" {
  value = module.psoxy_package.deployment_package_hash
}

output "path_to_deployment_jar" {
  value = local.should_upload_object ? "s3://${aws_s3_object.proxy_jar[0].bucket}/${aws_s3_object.proxy_jar[0].key}" : module.psoxy_package.path_to_deployment_jar
}

output "artifacts_bucket_name" {
  value = local.target_artifacts_bucket
}

output "filename" {
  value = module.psoxy_package.filename
}

output "pseudonym_salt" {
  description = "Value used to salt pseudonyms (SHA-256) hashes. If migrate to new deployment, you should copy this value."
  value       = random_password.pseudonym_salt.result
  sensitive   = true
}

output "api_gateway_v2" {
  # NOTE: filled based on `var.use_api_gateway_v2`, which is sufficient for Terraform to understand
  # pre-apply that it's going to have a non-null value
  value = var.use_api_gateway_v2 ? merge(
    {
      stage_invoke_url = aws_apigatewayv2_stage.live[0].invoke_url
    },
    aws_apigatewayv2_api.proxy_api[0]
  ) : null
}

output "api_gateway_v2_stage" {
  value = var.use_api_gateway_v2 ? aws_apigatewayv2_stage.live[0] : null
}

output "webhook_test_caller_role_arn" {
  value = var.enable_webhook_testing ? aws_iam_role.webhook-test-caller[0].arn : null
}

output "webhook_collection_gateway" {
  value = var.provision_webhook_collection_infra ? merge(
    {
      stage_invoke_url = aws_apigatewayv2_stage.webhook_collector[0].invoke_url
    },
    aws_apigatewayv2_api.webhook_collector_api[0]
  ) : null
}

output "webhook_collection_gateway_stage" {
  value = var.provision_webhook_collection_infra ? aws_apigatewayv2_stage.webhook_collector[0] : null
}

output "api_function_name_prefix" {
  description = "The prefix used for API function names"
  value       = local.api_function_name_prefix
}
