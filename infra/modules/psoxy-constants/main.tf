
module "env_id" {
  source = "../../modules/env-id"

  environment_name = var.environment_name
}


locals {

  # AWS Managed polices
  # see: https://docs.aws.amazon.com/IAM/latest/UserGuide/access_policies_managed-vs-inline.html#aws-managed-policies
  required_aws_roles_to_provision_host = {
    "arn:aws:iam::aws:policy/IAMFullAccess"                    = "IAMFullAccess"
    "arn:aws:iam::aws:policy/AmazonS3FullAccess"               = "AmazonS3FullAccess" # only if using bulk sources OR webhook-collection, although 95% do
    "arn:aws:iam::aws:policy/CloudWatchFullAccess"             = "CloudWatchFullAccess"
    "arn:aws:iam::aws:policy/AmazonSSMFullAccess"              = "AmazonSSMFullAccess"
    "arn:aws:iam::aws:policy/AWSLambda_FullAccess"             = "AWSLambda_FullAccess"
    "arn:aws:iam::aws:policy/AmazonSQSFullAccess"              = "AmazonSQSFullAccess"              # only if using webhook-collection
    "arn:aws:iam::aws:policy/AWSKeyManagementServicePowerUser" = "AWSKeyManagementServicePowerUser" # only if using webhook-collection AND using our terraform modules to manage authentication keys
  }
  # AWS managed policy required to consume Microsoft 365 data
  # (in addition to above)
  required_aws_managed_policies_to_consume_msft_365_source = {
    "arn:aws:iam::aws:policy/AmazonCognitoPowerUser" = "AmazonCognitoPowerUser"
  }

  # TODO: could restrict in future, but this is implicit
  account_id_resource_pattern = "*"

  aws_least_privileged_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # subset of iam:* that we actually need
          # "iam:AddUserToGroup",
          # "iam:AttachGroupPolicy",
          "iam:AttachRolePolicy",
          # "iam:AttachUserPolicy",
          # "iam:CreateAccessKey",
          # "iam:CreateAccountAlias",
          # "iam:CreateGroup",
          # "iam:CreateInstanceProfile",
          # "iam:CreateLoginProfile",
          "iam:CreatePolicy",
          "iam:CreatePolicyVersion",
          "iam:CreateRole",
          # "iam:CreateSAMLProvider",
          # "iam:CreateServiceLinkedRole",
          # "iam:CreateServiceSpecificCredential",
          # "iam:CreateUser",
          # "iam:CreateVirtualMFADevice",
          # "iam:DeactivateMFADevice",
          # "iam:DeleteAccessKey",
          # "iam:DeleteAccountAlias",
          # "iam:DeleteAccountPasswordPolicy",
          # "iam:DeleteGroup",
          # "iam:DeleteGroupPolicy",
          # "iam:DeleteInstanceProfile",
          # "iam:DeleteLoginProfile",
          "iam:DeletePolicy",
          "iam:DeletePolicyVersion",
          "iam:DeleteRole",
          "iam:DeleteRolePermissionsBoundary",
          "iam:DeleteRolePolicy",
          # "iam:DeleteSAMLProvider",
          # "iam:DeleteSSHPublicKey",
          # "iam:DeleteServerCertificate",
          # "iam:DeleteServiceLinkedRole",
          # "iam:DeleteServiceSpecificCredential",
          # "iam:DeleteSigningCertificate",
          # "iam:DeleteUser",
          # "iam:DeleteUserPermissionsBoundary",
          # "iam:DeleteUserPolicy",
          # "iam:DeleteVirtualMFADevice",
          # "iam:DetachGroupPolicy",
          "iam:DetachRolePolicy",
          # "iam:DetachUserPolicy",
          # "iam:EnableMFADevice",
          # "iam:GenerateCredentialReport",
          # "iam:GenerateOrganizationsAccessReport",
          # "iam:GenerateServiceLastAccessedDetails",
          # "iam:GetAccessKeyLastUsed",
          # "iam:GetAccountAuthorizationDetails",
          # "iam:GetAccountPasswordPolicy",
          # "iam:GetAccountSummary",
          # "iam:GetContextKeysForCustomPolicy",
          # "iam:GetContextKeysForPrincipalPolicy",
          # "iam:GetCredentialReport",
          # "iam:GetGroup",
          # "iam:GetGroupPolicy",
          # "iam:GetInstanceProfile",
          # "iam:GetLoginProfile",
          "iam:GetOpenIDConnectProvider",
          # "iam:GetOrganizationsAccessReport",
          "iam:GetPolicy",
          "iam:GetPolicyVersion",
          "iam:GetRole",
          "iam:GetRolePolicy",
          # "iam:GetSAMLProvider",
          # "iam:GetSSHPublicKey",
          # "iam:GetServerCertificate",
          # "iam:GetServiceLastAccessedDetails",
          # "iam:GetServiceLastAccessedDetailsWithEntities",
          # "iam:GetServiceLinkedRoleDeletionStatus",
          # "iam:GetUser",
          # "iam:GetUserPolicy",
          # "iam:ListAccessKeys",
          # "iam:ListAccountAliases",
          # "iam:ListAttachedGroupPolicies",
          "iam:ListAttachedRolePolicies",
          # "iam:ListAttachedUserPolicies",
          "iam:ListEntitiesForPolicy",
          # "iam:ListGroupPolicies",
          # "iam:ListGroups",
          # "iam:ListGroupsForUser",
          # "iam:ListInstanceProfiles",
          # "iam:ListInstanceProfilesForRole",
          # "iam:ListMFADevices",
          "iam:ListOpenIDConnectProviders",
          "iam:ListPolicies",
          "iam:ListPoliciesGrantingServiceAccess",
          "iam:ListPolicyVersions",
          "iam:ListRolePolicies",
          "iam:ListRoles",
          # "iam:ListSAMLProviders",
          # "iam:ListSSHPublicKeys",
          # "iam:ListServerCertificates",
          # "iam:ListServiceSpecificCredentials",
          # "iam:ListSigningCertificates",
          # "iam:ListUserPolicies",
          # "iam:ListUsers",
          # "iam:ListVirtualMFADevices",
          "iam:ListPolicyTags", # required if using default_tags
          "iam:ListRoleTags",   # required if using default_tags
          "iam:PassRole",       # seems required to attach roles to Lambda functions
          # "iam:PutGroupPolicy",
          "iam:PutRolePermissionsBoundary",
          "iam:PutRolePolicy",
          # "iam:PutUserPermissionsBoundary",
          # "iam:PutUserPolicy",
          "iam:RemoveClientIDFromOpenIDConnectProvider",
          # "iam:RemoveRoleFromInstanceProfile",
          # "iam:RemoveUserFromGroup",
          # "iam:ResetServiceSpecificCredential",
          # "iam:ResyncMFADevice",
          "iam:SetDefaultPolicyVersion",
          # "iam:SetSecurityTokenServicePreferences",
          # "iam:SimulateCustomPolicy",
          # "iam:SimulatePrincipalPolicy",
          # "iam:TagInstanceProfile",
          # "iam:TagMFADevice",
          "iam:TagOpenIDConnectProvider",
          "iam:TagPolicy",
          "iam:TagRole",
          "iam:TagSAMLProvider",
          # "iam:TagServerCertificate",
          # "iam:TagUser",
          # "iam:UntagInstanceProfile",
          # "iam:UntagMFADevice",
          "iam:UntagOpenIDConnectProvider",
          "iam:UntagPolicy",
          "iam:UntagRole",
          # "iam:UntagSAMLProvider",
          # "iam:UntagServerCertificate",
          # "iam:UntagUser",
          # "iam:UpdateAccessKey",
          # "iam:UpdateAccountPasswordPolicy",
          "iam:UpdateAssumeRolePolicy",
          # "iam:UpdateGroup",
          # "iam:UpdateLoginProfile",
          "iam:UpdateOpenIDConnectProviderThumbprint",
          "iam:UpdateRole",
          "iam:UpdateRoleDescription",
          # "iam:UpdateSAMLProvider",
          # "iam:UpdateSSHPublicKey",
          # "iam:UpdateServerCertificate",
          # "iam:UpdateServiceSpecificCredential",
          # "iam:UpdateSigningCertificate",
          # "iam:UpdateUser",
          # "iam:UploadSSHPublicKey",
          # "iam:UploadServerCertificate",
          # "iam:UploadSigningCertificate",
        ]
        Resource = [
          "arn:aws:iam::${local.account_id_resource_pattern}:policy/${module.env_id.id}*",
          "arn:aws:iam::${local.account_id_resource_pattern}:role/${module.env_id.id}*"
        ]
      },
      {
        Sid    = "OrganizationsRead"
        Effect = "Allow"
        Action = [
          "organizations:DescribeAccount",
          "organizations:DescribeOrganization",
          "organizations:DescribeOrganizationalUnit",
          "organizations:DescribePolicy",
          "organizations:ListChildren",
          "organizations:ListParents",
          "organizations:ListPolicies",
          "organizations:ListPoliciesForTarget",
          "organizations:ListRoots",
          "organizations:ListTargetsForPolicy"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          # subset of s3:* that we actually need
          "s3:AbortMultipartUpload",
          "s3:CreateBucket",
          "s3:DeleteBucket",
          "s3:DeleteBucketPolicy",
          "s3:DeleteObject",
          "s3:DeleteObjectTagging",
          "s3:DeleteObjectVersion",
          "s3:DeleteObjectVersionTagging",
          "s3:GetAccelerateConfiguration",
          "s3:GetAnalyticsConfiguration",
          "s3:GetBucketAcl",
          "s3:GetBucketCORS",
          "s3:GetBucketLocation",
          "s3:GetBucketLogging",
          "s3:GetBucketNotification",
          "s3:GetBucketObjectLockConfiguration",
          "s3:GetBucketPolicy",
          "s3:GetBucketPolicyStatus",
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketRequestPayment",
          "s3:GetBucketTagging",
          "s3:GetBucketVersioning",
          "s3:GetBucketWebsite",
          "s3:GetEncryptionConfiguration",
          "s3:GetInventoryConfiguration",
          "s3:GetLifecycleConfiguration",
          "s3:GetMetricsConfiguration",
          "s3:GetObject",
          "s3:GetObjectAcl",
          "s3:GetObjectLegalHold",
          "s3:GetObjectRetention",
          "s3:GetObjectTagging",
          # "s3:GetObjectTorrent",
          "s3:GetObjectVersion",
          "s3:GetObjectVersionAcl",
          "s3:GetObjectVersionForReplication",
          "s3:GetObjectVersionTagging",
          # "s3:GetObjectVersionTorrent",
          "s3:GetReplicationConfiguration",
          # "s3:ListAllMyBuckets",
          "s3:ListBucket", # don't love this, but seems needed
          # "s3:ListBucketByTags",
          # "s3:ListBucketMultipartUploads",
          # "s3:ListBucketVersions",
          # "s3:ListMultipartUploadParts",
          # "s3:PutAccelerateConfiguration",
          # "s3:PutAnalyticsConfiguration",
          "s3:PutBucketAcl",
          "s3:PutBucketCORS",
          "s3:PutBucketLogging",
          "s3:PutBucketNotification",
          "s3:PutBucketObjectLockConfiguration",
          "s3:PutBucketPolicy",
          "s3:PutBucketPublicAccessBlock",
          # "s3:PutBucketRequestPayment",
          "s3:PutBucketTagging",
          "s3:PutBucketVersioning",
          # "s3:PutBucketWebsite",
          "s3:PutEncryptionConfiguration",
          # "s3:PutInventoryConfiguration",
          "s3:PutLifecycleConfiguration",
          # "s3:PutMetricsConfiguration",
          "s3:PutObject",
          "s3:PutObjectTagging",        # required if using default_tags (e.g. proxy JAR upload when building from source)
          "s3:PutObjectVersionTagging", # required if using default_tags with versioned buckets
        ]
        Resource = [
          "arn:aws:s3::${local.account_id_resource_pattern}:${module.env_id.id}*",
          "arn:aws:s3::${local.account_id_resource_pattern}:${module.env_id.id}*/*"
        ]
      },
      {
        Sid : "CloudWatchLogsAccess",
        Effect : "Allow",
        Action : [
          "logs:CreateLogGroup",
          "logs:DeleteLogGroup",
          "logs:DescribeLogGroups",
          # "logs:DescribeLogStreams",
          # "logs:PutLogEvents",
          # "logs:DeleteLogStream",
          # "logs:CreateLogStream",
          "logs:PutRetentionPolicy",
          "logs:DeleteRetentionPolicy",
          "logs:DescribeResourcePolicies",
          # "logs:DescribeSubscriptionFilters",
          # "logs:PutSubscriptionFilter",
          # "logs:DeleteSubscriptionFilter",
          "logs:PutResourcePolicy",
          "logs:DeleteResourcePolicy",
          # Legacy LogGroup-suffixed tagging APIs (kept for older AWS provider versions)
          "logs:ListTagsLogGroup",
          "logs:TagLogGroup",
          "logs:UntagLogGroup",
          # Current tagging APIs used by hashicorp/aws (required if using default_tags)
          "logs:ListTagsForResource",
          "logs:TagResource",
          "logs:UntagResource",
        ],
        Resource : [
          "arn:aws:logs:*:${local.account_id_resource_pattern}:log-group:/aws/lambda/${module.env_id.id}*",
          # API Gateway / webhook collector access log groups are named with the deployment id prefix
          "arn:aws:logs:*:${local.account_id_resource_pattern}:log-group:${module.env_id.id}*",
          # seems how needed for initial log groups; uses 'logs:DescribeLogGroups' to enumerate streams, it seems
          "arn:aws:logs:*:${local.account_id_resource_pattern}:log-group::log-stream*",
        ]
      },
      {
        Sid    = "EventBridgeAccess"
        Effect = "Allow"
        Action = [
          "events:PutRule",
          "events:DeleteRule",
          "events:DescribeRule",
          "events:DisableRule",
          "events:EnableRule",
          "events:PutTargets",
          "events:RemoveTargets",
          "events:ListTargetsByRule",
          "events:ListTagsForResource",
          "events:TagResource",
          "events:UntagResource",
        ]
        Resource = "arn:aws:events:*:${local.account_id_resource_pattern}:rule/${module.env_id.id}*"
      },
      {
        # seems this needed by Terraform on account-level; avoids error like the following:
        # Error: describing SSM parameter (LST-PRIV_PSOXY_ENCRYPTION_KEY): AccessDeniedException: User: arn:aws:sts::123123123123123:assumed-role/MinProvisioner/aws-go-sdk-1717785438809132000 is not authorized to perform: ssm:DescribeParameters on resource: arn:aws:ssm:us-west-1:874171213677:* because no identity-based policy allows the ssm:DescribeParameters action
        Sid : "SSMParameterAccessAccountLevel",
        Effect : "Allow",
        Action : [
          "ssm:DescribeParameters",
        ]
        Resource : "arn:aws:ssm:*:${local.account_id_resource_pattern}:*"
      },
      {
        Sid : "SSMParameterAccess",
        Effect : "Allow",
        Action : [
          "ssm:AddTagsToResource",
          "ssm:DeleteParameter",
          "ssm:DeleteParameters",
          "ssm:GetParameter",
          "ssm:GetParameterHistory",
          "ssm:GetParameters",
          "ssm:GetParametersByPath",
          "ssm:GetResourcePolicies",
          "ssm:LabelParameterVersion",
          "ssm:ListTagsForResource",
          "ssm:PutParameter",
          "ssm:PutResourcePolicy",
          "ssm:RemoveTagsFromResource",
          "ssm:UnlabelParameterVersion",
        ],
        # convention here that SSM parameters are prefixed with the environment name
        Resource : "arn:aws:ssm:*:${local.account_id_resource_pattern}:parameter/${upper(module.env_id.id)}*"
      },
      {
        Sid    = "LambdaAccess"
        Effect = "Allow"
        Action = [
          # subset of lambda:* that we actually need
          "lambda:AddPermission",
          "lambda:CreateFunction",
          "lambda:DeleteFunction",
          "lambda:GetPolicy",
          "lambda:GetFunction",
          "lambda:GetFunctionConfiguration",
          "lambda:GetEventSourceMapping",
          "lambda:GetFunctionEventInvokeConfig",
          "lambda:GetFunctionConcurrency",
          "lambda:GetProvisionedConcurrencyConfig",
          "lambda:GetFunctionCodeSigningConfig",

          "lambda:ListVersionsByFunction",
          "lambda:ListProvisionedConcurrencyConfigs",
          "lambda:PutFunctionConcurrency",
          "lambda:PutFunctionEventInvokeConfig",
          "lambda:PutProvisionedConcurrencyConfig",
          "lambda:RemovePermission",

          # "lambda:InvokeFunction",
          "lambda:ListFunctions",
          "lambda:UpdateFunctionCode",
          "lambda:UpdateFunctionConfiguration",
          "lambda:UpdateEventSourceMapping",
          "lambda:DeleteEventSourceMapping",
          "lambda:DeleteFunctionEventInvokeConfig",
          "lambda:DeleteFunctionConcurrency",
          "lambda:ListTags",      # required if using default_tags
          "lambda:TagResource",   # required if using default_tags
          "lambda:UntagResource", # required if using default_tags

          # can drop these if using API gateway stuff
          "lambda:GetFunctionUrlConfig",
          "lambda:ListFunctionUrlConfigs",
          "lambda:UpdateFunctionUrlConfig",
          "lambda:DeleteFunctionUrlConfig",
          "lambda:CreateFunctionUrlConfig",

        ]
        Resource = "arn:aws:lambda:*:${local.account_id_resource_pattern}:function:${module.env_id.id}*"
      },
      {
        Sid    = "SQSAccess"
        Effect = "Allow"
        Action = [
          "sqs:CreateQueue",
          "sqs:DeleteQueue",
          "sqs:GetQueueAttributes",
          "sqs:GetQueueUrl",
          "sqs:ListQueues",
          "sqs:ListQueueTags",
          "sqs:SetQueueAttributes",
          "sqs:AddPermission",
          "sqs:RemovePermission",
          "sqs:TagQueue",
          "sqs:UntagQueue"
        ]
        Resource = "arn:aws:sqs:*:${local.account_id_resource_pattern}:${module.env_id.id}*"
      },
      { # need to provision KMS keys, aliases
        Sid    = "KMSAccess"
        Effect = "Allow"
        Action = [
          "kms:CreateKey",
          "kms:ScheduleKeyDeletion",
          "kms:CancelKeyDeletion",
          "kms:DescribeKey",
          "kms:GetKeyPolicy",
          "kms:PutKeyPolicy",
          "kms:ListKeyPolicies",
          "kms:ListResourceTags",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:CreateAlias",
          "kms:UpdateAlias",
          "kms:DeleteAlias",
          "kms:ListAliases"
        ]
        Resource = "arn:aws:kms:*:${local.account_id_resource_pattern}:*" # kms key ids are random UUIDs, so can't use env_id prefix to constrain
      }
    ]
  })

  # subset of https://docs.aws.amazon.com/aws-managed-policy/latest/reference/SecretsManagerReadWrite.html
  # as that seems like overkill
  #  - if you're going to use KMS to encrypt the secrets, then you'll need to add the KMS permissions
  #    on the key you intend to use.
  #  - you can/should modify the Resource part of this to limit to a subset of secrets, if this
  #    is being deployed to an AWS account that's used for purposes beyond this proxy deployment
  required_aws_policy_to_use_secrets_manager = {
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Effect" : "Allow",
        "Action" : [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret",
          "secretsmanager:ListSecrets",
          "secretsmanager:ListSecretVersionIds",
          "secretsmanager:GetResourcePolicy",
          "secretsmanager:ListTagsForResource",
          # "secretsmanager:GetRandomPassword",
          "secretsmanager:CreateSecret",
          "secretsmanager:UpdateSecret",
          "secretsmanager:DeleteSecret",
          "secretsmanager:PutSecretValue",
          "secretsmanager:RestoreSecret",
          "secretsmanager:ReplicateSecretToRegions",
          "secretsmanager:RemoveRegionsFromReplication",
          "secretsmanager:TagResource",
          "secretsmanager:UntagResource",
          # "secretsmanager:RotateSecret",
          # "secretsmanager:CancelRotateSecret",
          "secretsmanager:UpdateSecretVersionStage",
          # "secretsmanager:ModifyRotationRules",
          # "secretsmanager:RotateImmediately",
          # "secretsmanager:PutResourcePolicy",
          # "secretsmanager:DeleteResourcePolicy",
          # "secretsmanager:ValidateResourcePolicy",
          "secretsmanager:StopReplicationToReplica"
        ],
        "Resource" : "arn:aws:secretsmanager:*:*:secret:${module.env_id.id}*"
      }
    ]
  }


  # TODO: create IAM policy document, which installer could use to create their own policy as
  # alternative to using AWS Managed policies

  # initial GCP APIs that must be enabled in projects that will host the proxy.
  # (Terraform apply will enabled additional ones)
  required_gcp_apis_to_host = {
    # https://console.cloud.google.com/apis/library/iamcredentials.googleapis.com
    "iamcredentials.googleapis.com" = "IAM Service Account Credentials API",
    # https://console.cloud.google.com/apis/library/serviceusage.googleapis.com
    "serviceusage.googleapis.com" = "Service Usage API",
  }

  # Pub/Sub + Cloud Scheduler permissions that have always been bundled into required_gcp_perms_to_provision_host.
  # Kept there unchanged for backwards compatibility; TODO(0.8): drop from host, use the feature-specific outputs.
  required_gcp_perms_bundled_in_host_for_webhook_collectors = [
    "pubsub.topics.create",
    "pubsub.topics.get",
    "pubsub.topics.list",
    "pubsub.subscriptions.create",
    "pubsub.subscriptions.get",
    "pubsub.subscriptions.list",
    "cloudscheduler.jobs.create",
    "cloudscheduler.jobs.get",
    "cloudscheduler.jobs.list",
  ]

  # roles needed for any GCP-hosted proxy, excluding feature-specific ones (webhook collectors, async API, VPC,
  # external ALB)
  required_gcp_roles_to_provision_host_core = {
    "roles/storage.admin" = {
      display_name    = "Storage Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/storage#storage.admin"
    },
    "roles/iam.roleAdmin" = {
      display_name    = "IAM Role Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/iam#iam.roleAdmin"
    },
    "roles/resourcemanager.projectIamAdmin" = {
      display_name    = "Project IAM Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/resourcemanager#resourcemanager.projectIamAdmin"
    }
    "roles/secretmanager.admin" = {
      display_name    = "Secret Manager Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/secretmanager#secretmanager.admin"
    },
    "roles/iam.serviceAccountAdmin" = {
      display_name    = "Service Account Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/iam#iam.serviceAccountAdmin"
    },
    "roles/serviceusage.serviceUsageAdmin" = {
      display_name    = "Service Usage Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/serviceusage#serviceusage.serviceUsageAdmin"
    },
    "roles/cloudfunctions.developer" = {
      display_name    = "Cloud Functions Developer",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/cloudfunctions#cloudfunctions.developer"
    },
    "roles/run.admin" = {
      display_name    = "Cloud Run Admin",
      description_url = "https://docs.cloud.google.com/iam/docs/roles-permissions/run#run.admin"
    },
    "roles/compute.viewer" = {
      display_name    = "Compute Viewer",
      description_url = "https://docs.cloud.google.com/iam/docs/roles-permissions/compute#compute.viewer"
    },
    "roles/artifactregistry.editor" = {
      display_name    = "Artifact Registry Editor",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/artifactregistry#artifactregistry.editor"
    },
    # iam.serviceAccounts.actAs on the proxy's service accounts, to deploy Cloud Functions/Run that
    # run as them. Added in 0.7.5: the roles above never granted it, though the permission list did.
    "roles/iam.serviceAccountUser" = {
      display_name    = "Service Account User",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/iam#iam.serviceAccountUser"
    },
  }

  # unchanged for backwards compatibility: core + the Pub/Sub/Cloud Scheduler roles historically bundled in.
  # TODO(0.8): make this core-only; callers merge feature-specific groups as needed.
  required_gcp_roles_to_provision_host = merge(
    local.required_gcp_roles_to_provision_host_core,
    local.required_gcp_roles_bundled_in_host_for_webhook_collectors,
  )

  required_gcp_perms_to_provision_host_core = [
    # Project IAM administration
    "resourcemanager.projects.get",
    "resourcemanager.projects.getIamPolicy",
    "resourcemanager.projects.setIamPolicy",

    # Service Usage API management
    "serviceusage.services.enable",
    "serviceusage.services.get",
    "serviceusage.services.list",

    # IAM - custom roles and service accounts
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

    # Secret Manager
    "secretmanager.secrets.create",
    "secretmanager.secrets.delete",
    "secretmanager.secrets.get",
    "secretmanager.secrets.getIamPolicy",
    "secretmanager.secrets.list",
    "secretmanager.secrets.setIamPolicy",
    "secretmanager.secrets.update",
    # TBC: grant terrafrom SA the perms/roles to manage secret versions on those secrets it needs to manage
    # "secretmanager.versions.access",
    # "secretmanager.versions.add",
    # "secretmanager.versions.destroy",
    # "secretmanager.versions.disable",
    # "secretmanager.versions.enable",
    # "secretmanager.versions.get",
    # "secretmanager.versions.list",

    # Cloud Storage
    "storage.buckets.create",
    "storage.buckets.delete",
    "storage.buckets.get",
    "storage.buckets.getIamPolicy",
    "storage.buckets.list",
    "storage.buckets.setIamPolicy",
    "storage.buckets.update",
    # TBC: rather than grant these perms at project level, better for SA to grant itself objectAdmin on the buckets it needs to write to, right??
    # "storage.objects.create",
    # "storage.objects.delete",
    # "storage.objects.get",
    # "storage.objects.list",
    # "storage.objects.update",

    # Cloud Functions (Gen 2) and Cloud Run
    "cloudfunctions.functions.create",
    "cloudfunctions.functions.delete",
    "cloudfunctions.functions.get",
    "cloudfunctions.functions.list",
    "cloudfunctions.functions.setIamPolicy",
    "cloudfunctions.functions.update",
    "cloudfunctions.locations.list",
    "cloudfunctions.operations.get",
    "run.locations.list",
    "run.operations.get",
    "run.services.get",
    "run.services.getIamPolicy",
    "run.services.list",
    "run.services.setIamPolicy",
    "run.services.update",

    # Artifact Registry (create + update for initial apply; delete only needed for terraform destroy)
    "artifactregistry.locations.get",
    "artifactregistry.repositories.create",
    "artifactregistry.repositories.get",
    "artifactregistry.repositories.list",
    "artifactregistry.repositories.update",

    # Compute Engine (read-only for metadata access)
    "compute.projects.get",
    "compute.zones.get",
    "compute.zones.list",
  ]

  # unchanged for backwards compatibility (see required_gcp_roles_to_provision_host)
  required_gcp_perms_to_provision_host = concat(
    local.required_gcp_perms_to_provision_host_core,
    local.required_gcp_perms_bundled_in_host_for_webhook_collectors,
  )

  # roles historically bundled into required_gcp_roles_to_provision_host (backwards compatibility)
  required_gcp_roles_bundled_in_host_for_webhook_collectors = {
    "roles/pubsub.admin" = {
      display_name    = "Pub/Sub Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/pubsub#pubsub.admin"
    },
    "roles/cloudscheduler.admin" = {
      display_name    = "Cloud Scheduler Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/cloudscheduler#cloudscheduler.admin"
    }
  }

  # roles to provision webhook collectors (gcp-webhook-collector: Pub/Sub batching, Cloud Scheduler batch trigger),
  # beyond required_gcp_roles_to_provision_host_core. Managed signing keys are a separate, opt-in group below.
  required_gcp_roles_to_provision_webhook_collectors = local.required_gcp_roles_bundled_in_host_for_webhook_collectors

  required_gcp_perms_to_provision_webhook_collectors = distinct(concat(
    local.required_gcp_perms_bundled_in_host_for_webhook_collectors,
    [
      "pubsub.topics.update",
      "pubsub.topics.attachSubscription", # creating a subscription on the topic
      "pubsub.subscriptions.update",
      # IAM bindings on topic/subscription
      "pubsub.topics.getIamPolicy",
      "pubsub.topics.setIamPolicy",
      "pubsub.subscriptions.getIamPolicy",
      "pubsub.subscriptions.setIamPolicy",
      "cloudscheduler.jobs.update",
    ]
  ))

  # roles to provision Cloud KMS signing keys for webhook auth; only if any webhook collector sets
  # provision_auth_key (not needed when collectors accept supplied webhook_auth_public_keys). If you supply an
  # existing kms_key_ring, you can grant this on that key ring rather than project-wide.
  required_gcp_roles_to_provision_webhook_auth_keys = {
    "roles/cloudkms.admin" = {
      display_name    = "Cloud KMS Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/cloudkms#cloudkms.admin"
    },
  }

  required_gcp_perms_to_provision_webhook_auth_keys = [
    # key ring (created by gcp-host unless kms_key_ring is supplied)
    "cloudkms.keyRings.create",
    "cloudkms.keyRings.get",
    # signing key per collector, and its IAM bindings (collector verifies; test principals sign)
    "cloudkms.cryptoKeys.create",
    "cloudkms.cryptoKeys.get",
    "cloudkms.cryptoKeys.update",
    "cloudkms.cryptoKeys.getIamPolicy",
    "cloudkms.cryptoKeys.setIamPolicy",
  ]

  # roles to use async API processing (gcp-proxy-api: Pub/Sub output topic + subscription), beyond
  # required_gcp_roles_to_provision_host_core
  required_gcp_roles_to_use_async_api = {
    "roles/pubsub.admin" = {
      display_name    = "Pub/Sub Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/pubsub#pubsub.admin"
    },
  }

  required_gcp_perms_to_use_async_api = [
    "pubsub.topics.create",
    "pubsub.topics.get",
    "pubsub.topics.list",
    "pubsub.topics.update",
    "pubsub.topics.attachSubscription", # creating a subscription on the topic
    "pubsub.topics.getIamPolicy",
    "pubsub.topics.setIamPolicy",
    "pubsub.subscriptions.create",
    "pubsub.subscriptions.get",
    "pubsub.subscriptions.list",
    "pubsub.subscriptions.update",
  ]

  # assumes you actually need to create the subnetwork, VPC serverless connector; if your VPC, subnetwork, and connector exist,
  # you probably can avoid
  required_gcp_roles_to_use_vpc = {
    "roles/compute.networkAdmin" = {
      display_name    = "Compute Network Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/compute#compute.networkAdmin"
    },
    # TODO 0.7.x: possibly remove if no longer needed once serverless connector path is dropped
    "roles/vpcaccess.admin" = {
      display_name    = "VPC Access Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/vpcaccess#vpcaccess.admin"
    }
  }

  # When gcp-host provisions external_api_alb (global external ALB + optional Cloud Armor).
  # Not required when using api_connector_external_lb_host (customer-owned ALB).
  required_gcp_roles_to_use_external_api_alb = {
    "roles/compute.loadBalancerAdmin" = {
      display_name    = "Compute Load Balancer Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/compute#compute.loadBalancerAdmin"
    },
    "roles/compute.securityAdmin" = {
      display_name    = "Compute Security Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/compute#compute.securityAdmin"
    },
    # only when external_api_alb.domain is set (Google-managed TLS); omit for self-signed PoC
    "roles/certificatemanager.editor" = {
      display_name    = "Certificate Manager Editor",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/certificatemanager#certificatemanager.editor"
    },
  }

  # Permissions to provision external_api_alb via gcp-host / gcp-external-api-alb.
  # Suitable for a custom IAM role instead of required_gcp_roles_to_use_external_api_alb.
  # Names are IAM permission IDs. The global IP, regional serverless NEG, and load balancer
  # IDs below are included in roles/compute.loadBalancerAdmin. Certificate Manager uses
  # certs/certmaps/certmapentries, not the longer resource names.
  # There is no compute.sslCertificates.use or compute.globalForwardingRules.use permission.
  # Attaching a self-signed cert uses targetHttpsProxies.setSslCertificates plus sslCertificates.get.
  required_gcp_perms_to_use_external_api_alb = [
    # Reserved global IP and long-running Compute operations
    "compute.globalAddresses.create",
    "compute.globalAddresses.delete",
    "compute.globalAddresses.get",
    "compute.globalAddresses.list",
    "compute.globalAddresses.use",
    "compute.globalOperations.get",
    "compute.regionOperations.get",

    # Serverless NEGs, backend services, URL map, HTTPS proxy, forwarding rule
    "compute.regionNetworkEndpointGroups.create",
    "compute.regionNetworkEndpointGroups.delete",
    "compute.regionNetworkEndpointGroups.get",
    "compute.regionNetworkEndpointGroups.list",
    "compute.regionNetworkEndpointGroups.use",
    "compute.backendServices.create",
    "compute.backendServices.delete",
    "compute.backendServices.get",
    "compute.backendServices.list",
    "compute.backendServices.update",
    "compute.backendServices.use",
    "compute.backendServices.setSecurityPolicy",
    "compute.urlMaps.create",
    "compute.urlMaps.delete",
    "compute.urlMaps.get",
    "compute.urlMaps.list",
    "compute.urlMaps.update",
    "compute.urlMaps.use",
    "compute.targetHttpsProxies.create",
    "compute.targetHttpsProxies.delete",
    "compute.targetHttpsProxies.get",
    "compute.targetHttpsProxies.list",
    "compute.targetHttpsProxies.update",
    "compute.targetHttpsProxies.use",
    "compute.targetHttpsProxies.setUrlMap",
    "compute.targetHttpsProxies.setSslCertificates",
    "compute.targetHttpsProxies.setCertificateMap",
    "compute.globalForwardingRules.create",
    "compute.globalForwardingRules.delete",
    "compute.globalForwardingRules.get",
    "compute.globalForwardingRules.list",
    "compute.globalForwardingRules.setTarget",

    # Cloud Armor (when allowed_data_access_ip_blocks is set)
    "compute.securityPolicies.create",
    "compute.securityPolicies.delete",
    "compute.securityPolicies.get",
    "compute.securityPolicies.list",
    "compute.securityPolicies.update",
    "compute.securityPolicies.use",

    # Self-signed TLS PoC (external_api_alb without domain)
    "compute.sslCertificates.create",
    "compute.sslCertificates.delete",
    "compute.sslCertificates.get",
    "compute.sslCertificates.list",

    # Enable certificatemanager.googleapis.com when external_api_alb.domain is set.
    # Also included in the host provisioning permission set.
    "serviceusage.services.enable",
    "serviceusage.services.get",

    # Google-managed TLS (external_api_alb.domain)
    "certificatemanager.certs.create",
    "certificatemanager.certs.delete",
    "certificatemanager.certs.get",
    "certificatemanager.certs.list",
    "certificatemanager.certs.update",
    "certificatemanager.certs.use",
    "certificatemanager.certmaps.create",
    "certificatemanager.certmaps.delete",
    "certificatemanager.certmaps.get",
    "certificatemanager.certmaps.list",
    "certificatemanager.certmaps.update",
    "certificatemanager.certmaps.use",
    "certificatemanager.certmapentries.create",
    "certificatemanager.certmapentries.delete",
    "certificatemanager.certmapentries.get",
    "certificatemanager.certmapentries.list",
    "certificatemanager.certmapentries.update",
    "certificatemanager.operations.get",
    "certificatemanager.operations.list",
  ]

  # TODO: add list of permissions, which customer could use to create custom role as alternative
  min_gcp_permissions_to_host = toset([
    # Project IAM administration
    "resourcemanager.projects.get",
    "resourcemanager.projects.getIamPolicy",
    "resourcemanager.projects.setIamPolicy",

    # Service Usage API management
    "serviceusage.services.enable",
    "serviceusage.services.get",
    "serviceusage.services.list",

    # IAM - custom roles and service accounts
    "iam.roles.create",
    "iam.roles.delete",
    "iam.roles.get",
    "iam.roles.list",
    "iam.roles.undelete",
    "iam.roles.update",
    "iam.serviceAccountKeys.create",
    "iam.serviceAccountKeys.delete",
    "iam.serviceAccountKeys.get",
    "iam.serviceAccounts.actAs",
    "iam.serviceAccounts.create",
    "iam.serviceAccounts.delete",
    "iam.serviceAccounts.get",
    "iam.serviceAccounts.getIamPolicy",
    "iam.serviceAccounts.list",
    "iam.serviceAccounts.setIamPolicy",
    "iam.serviceAccounts.update",

    # Secret Manager
    "secretmanager.secrets.create",
    "secretmanager.secrets.delete",
    "secretmanager.secrets.get",
    "secretmanager.secrets.getIamPolicy",
    "secretmanager.secrets.list",
    "secretmanager.secrets.setIamPolicy",
    "secretmanager.secrets.update",
    "secretmanager.versions.access",
    "secretmanager.versions.add",
    "secretmanager.versions.destroy",
    "secretmanager.versions.disable",
    "secretmanager.versions.enable",
    "secretmanager.versions.get",
    "secretmanager.versions.list",

    # Cloud Storage
    "storage.buckets.create",
    "storage.buckets.delete",
    "storage.buckets.get",
    "storage.buckets.getIamPolicy",
    "storage.buckets.list",
    "storage.buckets.setIamPolicy",
    "storage.buckets.update",
    "storage.objects.create",
    "storage.objects.delete",
    "storage.objects.get",
    "storage.objects.list",
    "storage.objects.update",

    # Cloud Functions (Gen 2) and Cloud Run
    "cloudfunctions.functions.create",
    "cloudfunctions.functions.delete",
    "cloudfunctions.functions.get",
    "cloudfunctions.functions.list",
    "cloudfunctions.functions.setIamPolicy",
    "cloudfunctions.functions.update",
    "cloudfunctions.locations.list",
    "cloudfunctions.operations.get",
    "run.locations.list",
    "run.operations.get",
    "run.services.get",
    "run.services.getIamPolicy",
    "run.services.list",
    "run.services.setIamPolicy",
    "run.services.update",

    # Artifact Registry (create + update for initial apply; delete only needed for terraform destroy)
    "artifactregistry.locations.get",
    "artifactregistry.repositories.create",
    "artifactregistry.repositories.delete",
    "artifactregistry.repositories.get",
    "artifactregistry.repositories.list",
    "artifactregistry.repositories.update",

    # Pub/Sub
    "pubsub.subscriptions.create",
    "pubsub.subscriptions.delete",
    "pubsub.subscriptions.get",
    "pubsub.subscriptions.getIamPolicy",
    "pubsub.subscriptions.list",
    "pubsub.subscriptions.setIamPolicy",
    "pubsub.subscriptions.update",
    "pubsub.topics.create",
    "pubsub.topics.delete",
    "pubsub.topics.get",
    "pubsub.topics.getIamPolicy",
    "pubsub.topics.list",
    "pubsub.topics.setIamPolicy",
    "pubsub.topics.update",

    # Cloud Scheduler - async mode, webhooks
    "cloudscheduler.jobs.create",
    "cloudscheduler.jobs.delete",
    "cloudscheduler.jobs.get",
    "cloudscheduler.jobs.list",
    "cloudscheduler.jobs.enable", # ResumeJob authorizes as cloudscheduler.jobs.enable
    "cloudscheduler.jobs.pause",
    "cloudscheduler.jobs.run",
    "cloudscheduler.jobs.update",

    # Cloud KMS
    "cloudkms.cryptoKeyVersions.get",
    "cloudkms.cryptoKeyVersions.list",
    "cloudkms.cryptoKeyVersions.viewPublicKey",
    "cloudkms.cryptoKeys.create",
    "cloudkms.cryptoKeys.get",
    "cloudkms.cryptoKeys.getIamPolicy",
    "cloudkms.cryptoKeys.list",
    "cloudkms.cryptoKeys.setIamPolicy",
    "cloudkms.keyRings.create",
    "cloudkms.keyRings.get",
    "cloudkms.keyRings.list",
    "cloudkms.keyRings.setIamPolicy",

    # Eventarc (bulk collectors)
    "eventarc.locations.list",
    "eventarc.triggers.create",
    "eventarc.triggers.delete",
    "eventarc.triggers.get",
    "eventarc.triggers.list",
    "eventarc.triggers.update",

    # # VPC Access connectors (optional network egress)
    # "vpcaccess.connectors.create",
    # "vpcaccess.connectors.delete",
    # "vpcaccess.connectors.get",
    # "vpcaccess.connectors.list",
    # "vpcaccess.connectors.update",

    # # VPC network lookups referenced by connectors
    # "compute.networks.get",
    # "compute.subnetworks.get",
  ])




  # TODO: confirm that this is indeed the same list (believe it is)
  required_gcp_apis_to_provision_google_workspace_source = local.required_gcp_apis_to_host

  # Always needed to provision Google Workspace DWD service accounts, for both
  # api_client_auth_method = service_account_key (default) and workload_identity_federation.
  required_gcp_roles_to_provision_google_workspace_source = {
    "roles/iam.serviceAccountAdmin" = {
      display_name    = "Service Account Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/iam#iam.serviceAccountAdmin"
    },
    "roles/serviceusage.serviceUsageAdmin" = {
      display_name    = "Service Usage Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/serviceusage#serviceusage.serviceUsageAdmin"
    }
  }

  # Additional when api_client_auth_method = service_account_key (the default). Not needed for
  # workload_identity_federation (no downloaded JSON keys).
  required_gcp_roles_to_provision_google_workspace_source_with_sa_keys = {
    "roles/iam.serviceAccountKeyAdmin" = {
      display_name    = "Service Account Key Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/iam#iam.serviceAccountKeyAdmin"
    }
  }

  # Additional when api_client_auth_method = workload_identity_federation on an AWS host (WIF pool +
  # AWS provider). GCP hosts do not create a pool; Token Creator bindings use Service Account Admin
  # (iam.serviceAccounts.setIamPolicy) from the base role list above.
  required_gcp_roles_to_provision_google_workspace_source_with_wif = {
    "roles/iam.workloadIdentityPoolAdmin" = {
      display_name    = "Workload Identity Pool Admin",
      description_url = "https://cloud.google.com/iam/docs/roles-permissions/iam#iam.workloadIdentityPoolAdmin"
    }
  }

  # STS is AWS WIF only; IAM Credentials is also in required_gcp_apis_to_host / the GWS source APIs.
  required_gcp_apis_to_provision_google_workspace_source_with_wif = {
    "iamcredentials.googleapis.com" = "IAM Service Account Credentials API",
    "sts.googleapis.com"            = "Security Token Service API",
  }

  # Subset of Service Account Admin + Service Usage Admin; suitable for a custom IAM role covering
  # either auth method (create DWD SAs, bind Token Creator / Workload Identity User, enable APIs).
  required_gcp_perms_to_provision_google_workspace_source_base = [
    "iam.serviceAccounts.create",
    "iam.serviceAccounts.delete",
    "iam.serviceAccounts.get",
    "iam.serviceAccounts.getIamPolicy",
    "iam.serviceAccounts.list",
    "iam.serviceAccounts.setIamPolicy",
    "iam.serviceAccounts.update",
    "serviceusage.services.enable",
    "serviceusage.services.get",
    "serviceusage.services.list",
  ]

  # Additional permissions for downloaded service-account keys (api_client_auth_method =
  # service_account_key). These are in Service Account Key Admin, not in
  # required_gcp_roles_to_provision_google_workspace_source. Not required for
  # workload_identity_federation.
  required_gcp_perms_to_provision_google_workspace_source = [
    "iam.serviceAccountKeys.create",
    "iam.serviceAccountKeys.delete",
    "iam.serviceAccountKeys.get",
  ]

  # Additional permissions for AWS-hosted WIF (pool + provider). Subset of Workload Identity Pool
  # Admin. Not required on GCP hosts.
  required_gcp_perms_to_provision_google_workspace_source_with_wif = [
    "iam.workloadIdentityPoolProviders.create",
    "iam.workloadIdentityPoolProviders.delete",
    "iam.workloadIdentityPoolProviders.get",
    "iam.workloadIdentityPoolProviders.list",
    "iam.workloadIdentityPoolProviders.undelete",
    "iam.workloadIdentityPoolProviders.update",
    "iam.workloadIdentityPools.create",
    "iam.workloadIdentityPools.delete",
    "iam.workloadIdentityPools.get",
    "iam.workloadIdentityPools.list",
    "iam.workloadIdentityPools.undelete",
    "iam.workloadIdentityPools.update",
  ]

  required_azuread_roles_to_provision_msft_365_source = {
    "7ab1d382-f21e-4acd-a863-ba3e13f7da61" = "Cloud Application Administrator",
  }
}
