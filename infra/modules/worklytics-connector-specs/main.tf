locals {
  example_msft_user_guid                     = try(var.msft_365_connector_settings["example_msft_user_guid"], var.example_msft_user_guid)
  msft_teams_example_team_guid               = try(var.msft_365_connector_settings["msft_teams_example_team_guid"], var.msft_teams_example_team_guid)
  msft_teams_example_channel_guid            = try(var.msft_365_connector_settings["msft_teams_example_channel_guid"], var.msft_teams_example_channel_guid)
  msft_teams_example_chat_guid               = try(var.msft_365_connector_settings["msft_teams_example_chat_guid"], var.msft_teams_example_chat_guid)
  msft_teams_example_call_guid               = try(var.msft_365_connector_settings["msft_teams_example_call_guid"], var.msft_teams_example_call_guid)
  msft_teams_example_call_record_guid        = try(var.msft_365_connector_settings["msft_teams_example_call_record_guid"], var.msft_teams_example_call_record_guid)
  msft_teams_example_online_meeting_join_url = try(var.msft_365_connector_settings["msft_teams_example_online_meeting_join_url"], var.msft_teams_example_online_meeting_join_url)

  # example ids used to build msft-onedrive's example_api_calls; populate via
  # msft_365_connector_settings (e.g. `{ msft_onedrive_example_drive_id = "b!abc123..." }`) once you
  # have real values (from a `GET /v1.0/users/{EXAMPLE_MSFT_USER_GUID}/drives` or `.../groups/{EXAMPLE_MSFT_GROUP_GUID}/drives`
  # response, and a `driveItem.id` from that drive's `delta` feed, respectively).
  example_msft_group_guid        = try(var.msft_365_connector_settings["example_msft_group_guid"], "{EXAMPLE_MSFT_GROUP_GUID}")
  msft_onedrive_example_drive_id = try(var.msft_365_connector_settings["msft_onedrive_example_drive_id"], "{EXAMPLE_MSFT_ONEDRIVE_DRIVE_ID}")
  msft_onedrive_example_item_id  = try(var.msft_365_connector_settings["msft_onedrive_example_item_id"], "{EXAMPLE_MSFT_ONEDRIVE_ITEM_ID}")
}

# TODO: arguably it does make sense to have these in yaml, and read them from there; bc YAML gives
# more interoperability than in a .tf file


# initial deployment time; in effect, timestamp of first `terraform apply`; will persist into the
# terraform state.
# we derive various API example calls from this; if we used `timestamp()` method, the example TODOs
# and scripts would show changes on every apply
# see https://registry.terraform.io/providers/hashicorp/time/latest/docs/resources/static
# q: possibly better to declare this at root, and pass in as a variable? would reduce noise
#    (one resource, instead of 3 because 'worklytics-connector-specs' is reference 3 times)
resource "time_static" "deployment" {

}

locals {
  standard_config_values = {
    oauth_refresh_token_lock = {
      # NOTE: in GCP case, this is NEVER actually filled with a value; lock is done by labeling the secret
      name : "OAUTH_REFRESH_TOKEN"
      writable : true
      lockable : true   # nonsensical; this parameter/secret IS the lock. it's really the tokens that should have lockable:true
      sensitive : false # not sensitive; this just represents lock of the refresh of the token, not hold token value itself # NO, as of 2025, AWS also seems to be using a separate one with 'lock' suffix
      value_managed_by_tf : false
      description : "Used to 'lock' the token refresh flow, so multiple processes don't refresh tokens concurrently. Filled by Proxy instance. Not sensitive."
    }
  }

  # 3 days before the sample date, for interesting API calls (without repeating computation a dozen times)
  example_api_calls_sample_interval_start = timeadd(var.example_api_calls_sample_date, "-72h")

  anthropic_api_headers = {
    "anthropic-version" = "2023-06-01"
  }

  # Usage and Cost Analytics API (/v1/organizations/analytics/{usage,cost}) is in beta; requires opt-in header
  anthropic_analytics_usage_cost_api_headers = merge(local.anthropic_api_headers, {
    "anthropic-beta" = "analytics-usage-cost-2026-08-24"
  })

  chat_gpt_enterprise_example_workspace_id = coalesce(var.chat_gpt_enterprise_example_workspace_id, try(var.connector_settings["chat_gpt_enterprise_example_workspace_id"], null), "YOUR_WORKSPACEID")
  # Organization Id is optional (COSTS collection only); keep it `null` when unconfigured so
  # `settings_to_provide` leaves the Worklytics field blank rather than autofilling an invalid id.
  chat_gpt_enterprise_organization_id         = try(var.connector_settings["chat_gpt_enterprise_example_organization_id"], null)
  chat_gpt_enterprise_example_organization_id = coalesce(local.chat_gpt_enterprise_organization_id, "YOUR_ORGANIZATIONID")
  confluence_example_cloud_id                 = coalesce(var.confluence_example_cloud_id, try(var.connector_settings["confluence_example_cloud_id"], null), "YOUR_confluence_example_cloud_id")
  confluence_example_group_id                 = coalesce(var.confluence_example_group_id, try(var.connector_settings["confluence_example_group_id"], null), "YOUR_confluence_example_group_id")
  jira_example_cloud_id                       = coalesce(var.jira_cloud_id, try(var.connector_settings["jira_cloud_id"], null), "YOUR_JIRA_CLOUD_ID")
  jira_server_url                             = coalesce(var.jira_server_url, try(var.connector_settings["jira_server_url"], null), "YOUR_JIRA_SERVER_URL")
  jira_example_issue_id                       = coalesce(var.jira_example_issue_id, var.example_jira_issue_id, try(var.connector_settings["jira_example_issue_id"], null), "YOUR_JIRA_EXAMPLE_ISSUE_ID")
  atlassian_organization_id                   = coalesce(var.atlassian_organization_id, try(var.connector_settings["atlassian_organization_id"], null), "YOUR_ATLASSIAN_ORG_ID")
  github_installation_id                      = coalesce(var.github_installation_id, try(var.connector_settings["github_installation_id"], null), "YOUR_GITHUB_INSTALLATION_ID")
  github_copilot_installation_id              = coalesce(var.github_copilot_installation_id, try(var.connector_settings["github_copilot_installation_id"], null), "YOUR_GITHUB_COPILOT_INSTALLATION_ID")
  github_enterprise_server_host               = coalesce(var.github_api_host, var.github_enterprise_server_host != "" ? var.github_enterprise_server_host : null, try(var.connector_settings["github_enterprise_server_host"], null), "YOUR_GITHUB_ENTERPRISE_SERVER_HOST")
  github_enterprise_server_version            = var.github_enterprise_server_version != "v3" ? var.github_enterprise_server_version : try(var.connector_settings["github_enterprise_server_version"], "v3")
  github_organization                         = coalesce(var.github_organization, try(var.connector_settings["github_organization"], null), "YOUR_GITHUB_ORGANIZATION_NAME")
  github_first_organization                   = split(",", local.github_organization)[0]
  github_example_repository                   = coalesce(var.github_example_repository, try(var.connector_settings["github_example_repository"], null), "YOUR_GITHUB_EXAMPLE_REPOSITORY_NAME")
  gitlab_example_group_id                     = coalesce(var.gitlab_example_group_id, try(var.connector_settings["gitlab_example_group_id"], null), "YOUR_GITLAB_GROUP_ID")
  gitlab_example_project_id                   = coalesce(var.gitlab_example_project_id, try(var.connector_settings["gitlab_example_project_id"], null), "YOUR_GITLAB_PROJECT_ID")

  # Shared GraphQL example for GitHub connectors. GraphQL `variables.org` uses github_first_organization
  # (first value when github_organization is comma-separated). REST `/users/{USERNAME}` placeholders are
  # defined on each GitHub connector's example_api_calls block below; `{USERNAME}` MUST be a
  # reversible-pseudonym token (`p~` + ≥43 base64url chars) of a `login` from GET /orgs/{ORG}/members.
  github_graphql_example_request = {
    method       = "POST"
    path         = "/graphql"
    content_type = "application/json"
    body = jsonencode({
      query = "query($org: String!) { organization(login: $org) { membersWithRole(first: 10) { edges { node { login email } } } } }"
      variables = {
        org = local.github_first_organization
      }
    })
  }
  github_enterprise_server_graphql_example_request = merge(local.github_graphql_example_request, {
    path = "/api/graphql"
  })
  # Normalize gitlab_url by stripping protocol prefix (https:// or http://) and trailing slash
  gitlab_url_raw                = var.gitlab_url != "https://gitlab.com" ? var.gitlab_url : try(var.connector_settings["gitlab_url"], "https://gitlab.com")
  gitlab_url                    = replace(trimsuffix(local.gitlab_url_raw, "/"), "/^https?:\\/\\//", "")
  gong_instance_subdomain       = trimsuffix(coalesce(var.gong_instance_subdomain, try(var.connector_settings["gong_instance_subdomain"], null), "YOUR_GONG_INSTANCE_SUBDOMAIN"), ".api")
  glean_instance_subdomain      = coalesce(var.glean_instance_subdomain, try(var.connector_settings["glean_instance_subdomain"], null), "YOUR_GLEAN_INSTANCE_SUBDOMAIN")
  salesforce_example_account_id = coalesce(var.salesforce_example_account_id, try(var.connector_settings["salesforce_example_account_id"], null), "{ANY_ACCOUNT_ID}")
  salesforce_domain             = var.salesforce_domain != "" ? var.salesforce_domain : try(var.connector_settings["salesforce_domain"], "")

  oauth_long_access_connectors = {
    asana = {
      source_kind : "asana",
      availability : "ga",
      enable_by_default : false,
      worklytics_connector_id : "asana-psoxy"
      display_name : "Asana"
      worklytics_connector_name : "Asana via Psoxy"
      target_host : "app.asana.com"
      source_auth_strategy : "oauth2_access_token"
      environment_variables : {}
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
      ]
      reserved_concurrent_executions : null
      enable_async_processing : false
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # Path params: `{ANY_WORKSPACE_GID}` from GET /workspaces; `{ANY_TEAM_GID}` from GET .../teams;
      # `{ANY_PROJECT_GID}` from GET .../projects; `{ANY_TASK_GID}` from GET /tasks?project={ANY_PROJECT_GID}.
      example_api_calls : [
        "/api/1.0/workspaces",
        "/api/1.0/users?workspace={ANY_WORKSPACE_GID}&limit=10",
        "/api/1.0/workspaces/{ANY_WORKSPACE_GID}/teams?limit=10",
        "/api/1.0/teams/{ANY_TEAM_GID}/projects?limit=20",
        "/api/1.0/tasks?project={ANY_PROJECT_GID}&limit=10",
        "/api/1.0/tasks/{ANY_TASK_GID}",
        "/api/1.0/tasks/{ANY_TASK_GID}/stories",
        "/api/1.0/tasks/{ANY_TASK_GID}/subtasks",
        "/api/1.0/workspaces/{ANY_WORKSPACE_GID}/tasks/search?modified_at.after=2024-01-01T00:00:00.000Z",
      ]
      external_token_todo : <<EOT
  1. Create a [Service Account User + token](https://asana.com/guide/help/premium/service-accounts)
    or a [Personal Access Token](https://developers.asana.com/docs/personal-access-token) for a
    sufficiently privileged user (who can see all the workspaces/teams/projects/tasks you wish to
    import to Worklytics via this connection).
  2. Update the content of PSOXY_ASANA_ACCESS_TOKEN variable with the previous token value obtained
EOT
    }
    chatgpt-enterprise = {
      source_kind : "chatgpt-enterprise",
      availability : "beta",
      enable_by_default : false,
      worklytics_connector_id : "chatgpt-enterprise-psoxy"
      display_name : "ChatGPT Enterprise"
      worklytics_connector_name : "ChatGPT Enterprise via Psoxy"
      target_host : "api.chatgpt.com"
      source_auth_strategy : "oauth2_access_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN" # ChatGPT Admin Console "Admin key" (Bearer). A Platform API key is a different credential; see instructions.tftpl.
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      settings_to_provide = {
        "Workspace Id"    = local.chat_gpt_enterprise_example_workspace_id
        "Organization Id" = local.chat_gpt_enterprise_organization_id
      }
      reserved_concurrent_executions : null
      enable_async_processing : true
      enable_side_output : false
      environment_variables : {
        # Opt out of the default (follow 3xx). ChatGPT issues Location URLs that the async
        # intercept path should GET without source auth; do not change the global default.
        FOLLOW_REDIRECTS : "FALSE"
      }
      example_api_calls_user_to_impersonate : null
      # `{WORKSPACE_ID}`: ChatGPT Enterprise workspace id (Worklytics "Workspace Id" / connector_settings.chat_gpt_enterprise_example_workspace_id).
      # `{LOG_FILE_ID}`: a log file id from GET .../logs.
      # `{ORGANIZATION_ID}`: ChatGPT organization id (Worklytics "Organization Id" / connector_settings.chat_gpt_enterprise_example_organization_id);
      #   optional - only needed to collect COSTS (usage/billing) data via the organization-scoped `/logs` route below.
      example_api_calls : [
        "/v1/compliance/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/projects",
        "/v1/compliance/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/gpts",
        "/v1/compliance/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/users",
        "/v1/compliance/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/automations",
        "/v1/compliance/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/logs",
        "/v1/compliance/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/logs/{LOG_FILE_ID}",
        "/v1/compliance/organizations/${local.chat_gpt_enterprise_example_organization_id}/logs?event_type=COSTS&after=${time_static.deployment.unix - 86400 * 30}",
        "/v1/compliance/organizations/${local.chat_gpt_enterprise_example_organization_id}/logs/{LOG_FILE_ID}",
      ]
      external_token_todo : templatefile("${path.module}/docs/chatgpt/enterprise/instructions.tftpl", {
        workspace_id                = local.chat_gpt_enterprise_example_workspace_id,
        organization_id             = local.chat_gpt_enterprise_example_organization_id,
        path_to_instance_parameters = "PSOXY_CHATGPT_ENTERPRISE_"
      })
    }
    # DEPRECATED: OpenAI is deprecating the Codex-only /v1/analytics/codex/workspaces/{workspace_id}/usage
    # endpoint this uses, in favor of the combined ChatGPT+Codex endpoint - see chatgpt-enterprise-analytics below.
    codex-enterprise-analytics = {
      source_kind : "codex-enterprise-analytics",
      availability : "deprecated",
      enable_by_default : false,
      worklytics_connector_id : "codex-enterprise-analytics-psoxy"
      display_name : "Codex Enterprise Analytics"
      worklytics_connector_name : "Codex Enterprise Analytics via Psoxy"
      target_host : "api.chatgpt.com"
      source_auth_strategy : "oauth2_access_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN" # OpenAI calls this a 'Platform API key', but it's actually an access token
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      settings_to_provide = {
        "Workspace Id" = local.chat_gpt_enterprise_example_workspace_id
      }
      example_api_calls_user_to_impersonate : null
      example_api_calls : [
        "/v1/analytics/codex/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/usage?start_time=${time_static.deployment.unix - 86400 * 30}&end_time=${time_static.deployment.unix}",
      ]
      external_token_todo : templatefile("${path.module}/docs/chatgpt/codex-enterprise-analytics/instructions.tftpl", {
        workspace_id                = local.chat_gpt_enterprise_example_workspace_id,
        path_to_instance_parameters = "PSOXY_CODEX_ENTERPRISE_ANALYTICS_"
      })
    }
    chatgpt-enterprise-analytics = {
      source_kind : "chatgpt-enterprise-analytics",
      availability : "beta",
      enable_by_default : false,
      worklytics_connector_id : "chatgpt-enterprise-analytics-psoxy"
      display_name : "ChatGPT Enterprise Analytics"
      worklytics_connector_name : "ChatGPT Enterprise Analytics via Psoxy"
      target_host : "api.chatgpt.com"
      source_auth_strategy : "oauth2_access_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN" # ChatGPT Admin Console "Admin key" (Bearer). A Platform API key is a different credential; see instructions.tftpl.
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      settings_to_provide = {
        "Workspace Id" = local.chat_gpt_enterprise_example_workspace_id
      }
      example_api_calls_user_to_impersonate : null
      example_api_calls : [
        "/v1/analytics/workspaces/${local.chat_gpt_enterprise_example_workspace_id}/usage?start_time=${time_static.deployment.unix - 86400 * 30}&end_time=${time_static.deployment.unix}",
      ]
      external_token_todo : templatefile("${path.module}/docs/chatgpt/chatgpt-enterprise-analytics/instructions.tftpl", {
        workspace_id                = local.chat_gpt_enterprise_example_workspace_id,
        path_to_instance_parameters = "PSOXY_CHATGPT_ENTERPRISE_ANALYTICS_"
      })
    }
    claude = {
      source_kind : "claude"
      availability : "beta",
      enable_by_default : false
      worklytics_connector_id : "claude-psoxy"
      display_name : "Claude",
      worklytics_connector_name : "Claude via Psoxy"
      target_host : "api.anthropic.com"
      source_auth_strategy : "claude_admin_api_key"
      secured_variables : [
        {
          name : "ADMIN_API_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ]
      # `{ORGANIZATION_UUID}` from GET .../organizations. `{CHAT_ID}` from GET .../apps/chats.
      # `{LOCAL_SESSION_ID}` from GET .../apps/sessions/local. `{CLAUDE_REMOTE_SESSION_ID}` from GET .../apps/sessions/remote.
      example_api_requests : [
        {
          method : "GET"
          path : "/v1/compliance/organizations"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/organizations/{ORGANIZATION_UUID}/users"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/activities"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/apps/chats"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/apps/chats/{CHAT_ID}/messages"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/apps/sessions/local"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/apps/sessions/local/{LOCAL_SESSION_ID}/messages"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/apps/sessions/remote"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/compliance/apps/sessions/remote/{CLAUDE_REMOTE_SESSION_ID}/messages"
          headers : local.anthropic_api_headers
        }
      ],
      external_token_todo : templatefile("${path.module}/docs/claude/claude_instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_CLAUDE_"
      })
      instructions_template = "${path.module}/docs/claude/instructions.tftpl"
    }
    claude-enterprise-analytics = {
      source_kind : "claude-enterprise-analytics"
      availability : "beta",
      enable_by_default : false
      worklytics_connector_id : "claude-enterprise-analytics-psoxy"
      display_name : "Claude Enterprise Analytics",
      worklytics_connector_name : "Claude Enterprise Analytics via Psoxy"
      target_host : "api.anthropic.com"
      source_auth_strategy : "claude_admin_api_key"
      secured_variables : [
        {
          name : "ADMIN_API_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ]
      example_api_requests : [
        {
          method : "GET"
          path : "/v1/organizations/analytics/users?date=${formatdate("YYYY-MM-DD", var.example_api_calls_sample_date)}"
        },
        {
          method : "GET"
          path : "/v1/organizations/analytics/apps/chat/projects?date=${formatdate("YYYY-MM-DD", var.example_api_calls_sample_date)}"
        },
        {
          method : "GET"
          path : "/v1/organizations/analytics/user_usage_report?starting_at=${formatdate("YYYY-MM-DD", local.example_api_calls_sample_interval_start)}&ending_at=${formatdate("YYYY-MM-DD", var.example_api_calls_sample_date)}&bucket_width=1d"
        },
        {
          method : "GET"
          path : "/v1/organizations/analytics/user_cost_report?starting_at=${formatdate("YYYY-MM-DD", local.example_api_calls_sample_interval_start)}&ending_at=${formatdate("YYYY-MM-DD", var.example_api_calls_sample_date)}&bucket_width=1d"
        },
        {
          method : "GET"
          path : "/v1/organizations/analytics/usage?starting_at=${formatdate("YYYY-MM-DD'T'00:00:00Z", local.example_api_calls_sample_interval_start)}&ending_at=${formatdate("YYYY-MM-DD'T'00:00:00Z", var.example_api_calls_sample_date)}&time_bucket_width=1d&group_by[]=actor&group_by[]=product"
          headers : local.anthropic_analytics_usage_cost_api_headers
        },
        {
          method : "GET"
          path : "/v1/organizations/analytics/cost?starting_at=${formatdate("YYYY-MM-DD'T'00:00:00Z", local.example_api_calls_sample_interval_start)}&ending_at=${formatdate("YYYY-MM-DD'T'00:00:00Z", var.example_api_calls_sample_date)}&time_bucket_width=1d&group_by[]=actor&group_by[]=product"
          headers : local.anthropic_analytics_usage_cost_api_headers
        },
        {
          method : "GET"
          path : "/v1/organizations/spend_limits/effective?limit=20"
        },
        {
          method : "GET"
          path : "/v1/organizations/spend_limits/{SPEND_LIMIT_ID}"
        },
        {
          method : "GET"
          path : "/v1/organizations/spend_limit_increase_requests?limit=50"
        },
        {
          method : "GET"
          path : "/v1/organizations/spend_limit_increase_requests/{SPEND_LIMIT_INCREASE_REQUEST_ID}"
        }
      ],
      external_token_todo : templatefile("${path.module}/docs/claude/claude_enterprise_analytics_instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_CLAUDE_ENTERPRISE_ANALYTICS_"
      })
    }
    claude-code = {
      source_kind : "claude-code"
      availability : "beta",
      enable_by_default : false
      worklytics_connector_id : "claude-code-psoxy"
      display_name : "Claude Code",
      worklytics_connector_name : "Claude Code via Psoxy"
      target_host : "api.anthropic.com"
      source_auth_strategy : "claude_admin_api_key"
      secured_variables : [
        {
          name : "ADMIN_API_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ]
      example_api_requests : [
        {
          method : "GET"
          path : "/v1/organizations/users"
          headers : local.anthropic_api_headers
        },
        {
          method : "GET"
          path : "/v1/organizations/usage_report/claude_code"
          headers : local.anthropic_api_headers
        }
      ],
      external_token_todo : templatefile("${path.module}/docs/claude/claude_code_instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_CLAUDE_CODE_"
      })
      instructions_template = "${path.module}/docs/claude/instructions.tftpl"
    }
    cursor = {
      source_kind : "cursor",
      availability : "beta",
      enable_by_default : false,
      worklytics_connector_id : "cursor-psoxy"
      display_name : "Cursor"
      worklytics_connector_name : "Cursor via Psoxy"
      target_host : "api.cursor.com"
      source_auth_strategy : "basic_auth" # cursor API uses basic auth (RFC 7617 Section 2, with API key as 'user-id' and no password
      secured_variables : [
        {
          name : "BASIC_AUTH_USER_ID" # cursor's UX calls this an 'API Key', but it's actually a Basic Auth 'user-id'; should we have aliases or something?
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      example_api_requests : [
        {
          method = "GET"
          path   = "/teams/members"
        },
        {
          method = "POST"
          path   = "/teams/daily-usage-data"
          body = jsonencode({
            startDate = (time_static.deployment.unix - 86400 * 30) - 1000,
            endDate   = time_static.deployment.unix * 1000
          })
        },
        {
          method = "POST"
          path   = "/teams/filtered-usage-events"
          body = jsonencode({
            startDate = (time_static.deployment.unix - 86400 * 30) - 1000,
            endDate   = time_static.deployment.unix * 1000
          })
        }
      ]
      external_token_todo : templatefile("${path.module}/docs/cursor/instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_CURSOR_"
      })
    }
    glean = {
      source_kind : "glean",
      availability : "beta",
      enable_by_default : false,
      worklytics_connector_id : "glean-psoxy"
      display_name : "Glean"
      worklytics_connector_name : "Glean via Psoxy"
      target_host : "${local.glean_instance_subdomain}.glean.com"
      source_auth_strategy : "oauth2_access_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      example_api_requests : [
        {
          method       = "POST"
          path         = "/rest/api/v1/listentities"
          content_type = "application/json"
          body = jsonencode({
            entityType = "PERSON"
            pageSize   = 100
          })
        },
        {
          method       = "POST"
          path         = "/rest/api/v1/insights"
          content_type = "application/json"
          body = jsonencode({
            request = {
              overviewRequest = {
                dayRange = {
                  start = {
                    daysFromNow = -30
                  }
                  end = {
                    daysFromNow = 0
                  }
                }
              }
            }
          })
        }
      ]
      external_token_todo : templatefile("${path.module}/docs/glean/instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_GLEAN_"
      })
    }
    github = {
      source_kind : "github",
      availability : "ga",
      enable_by_default : false,
      worklytics_connector_id : "github-enterprise-psoxy"
      display_name : "Github Enterprise"
      worklytics_connector_name : "Github Enterprise via Psoxy"
      target_host : "api.github.com"
      source_auth_strategy : "oauth2_refresh_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "PRIVATE_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
      ],
      environment_variables : {
        GRANT_TYPE : "certificate_credentials"
        TOKEN_RESPONSE_TYPE : "GITHUB_ACCESS_TOKEN"
        REFRESH_ENDPOINT : "https://api.github.com/app/installations/${local.github_installation_id}/access_tokens"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
        "GitHub Organization" = local.github_organization
      }
      reserved_concurrent_executions : null
      enable_async_processing : false
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # Path params: `{ORG}`/`{OWNER}` = github_organization; `{REPO}` = github_example_repository;
      # `{TEAM_SLUG}` from GET /orgs/{ORG}/teams; `{ISSUE_NUMBER}`/`{PULL_NUMBER}` from issues/pulls lists;
      # `{REF}`/`{COMMIT_SHA}` from GET .../commits; `{COMMENT_ID}`/`{REVIEW_ID}` from the matching comments/reviews lists;
      # `{USERNAME}` MUST be a reversible pseudonym (`p~...`) of a `login` from GET /orgs/{ORG}/members.
      example_api_calls : [
        "/orgs/${local.github_organization}/repos",
        "/orgs/${local.github_organization}/members",
        "/orgs/${local.github_organization}/teams",
        "/orgs/${local.github_organization}/teams/{TEAM_SLUG}/members",
        "/orgs/${local.github_organization}/audit-log",
        "/users/{USERNAME}",
        "/repos/${local.github_organization}/${local.github_example_repository}/branches",
        "/repos/${local.github_organization}/${local.github_example_repository}/events",
        "/repos/${local.github_organization}/${local.github_example_repository}/commits",
        "/repos/${local.github_organization}/${local.github_example_repository}/commits/{REF}",
        "/repos/${local.github_organization}/${local.github_example_repository}/commits/{COMMIT_SHA}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/comments/{COMMENT_ID}/reactions",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/events",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/timeline",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/reactions",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/comments/{COMMENT_ID}/reactions",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/reviews",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/reviews/{REVIEW_ID}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/commits",
      ]
      example_api_requests : [
        local.github_graphql_example_request,
      ]
      external_token_todo : templatefile("${path.module}/docs/github/enterprise-cloud-instructions.tftpl", {
        github_organization         = local.github_organization,
        path_to_instance_parameters = "PSOXY_GITHUB_"
      })
      # q: what to do with this?  unlike other general template case, it requires `github_organization` to be set somehow ...
      # instructions_template = "${path.module}/docs/github/enterprise-cloud-instructions.tftpl"
    }
    github-copilot = {
      source_kind : "github-copilot",
      availability : "alpha",
      enable_by_default : false,
      worklytics_connector_id : "github-copilot-psoxy"
      display_name : "Github Copilot"
      worklytics_connector_name : "Github Copilot via Psoxy"
      target_host : "api.github.com"
      source_auth_strategy : "oauth2_refresh_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "PRIVATE_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
      ],
      environment_variables : {
        GRANT_TYPE : "certificate_credentials"
        TOKEN_RESPONSE_TYPE : "GITHUB_ACCESS_TOKEN"
        REFRESH_ENDPOINT : "https://api.github.com/app/installations/${local.github_copilot_installation_id}/access_tokens"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
        "GitHub Organization" = local.github_organization
      }
      reserved_concurrent_executions : null
      enable_async_processing : false
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # Path params: `{ORG}` = github_organization; `{TEAM_SLUG}` from GET /orgs/{ORG}/teams;
      # `{USERNAME}` MUST be a reversible pseudonym (`p~...`) of a `login` from GET /orgs/{ORG}/members.
      example_api_calls : [
        "/orgs/${local.github_organization}/members",
        "/orgs/${local.github_organization}/teams",
        "/orgs/${local.github_organization}/teams/{TEAM_SLUG}/members",
        "/orgs/${local.github_organization}/audit-log",
        "/orgs/${local.github_organization}/copilot/billing/seats",
        "/users/{USERNAME}",
      ]
      example_api_requests : [
        local.github_graphql_example_request,
      ]
      external_token_todo : templatefile("${path.module}/docs/github/copilot-instructions.tftpl", {
        github_organization         = local.github_organization,
        path_to_instance_parameters = "PSOXY_GITHUB_COPILOT_"
      })
    }
    github-enterprise-server = {
      source_kind : "github-enterprise-server",
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "github-enterprise-server-psoxy"
      display_name : "GitHub Enterprise Server"
      worklytics_connector_name : "GitHub Enterprise Server via Psoxy"
      target_host : local.github_enterprise_server_host
      source_auth_strategy : "oauth2_refresh_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "REFRESH_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true # not really, but simpler this way; and some may want it treated as sensitive, since would be req'd to brute-force app tokens or something
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
      ],
      environment_variables : {
        GRANT_TYPE : "refresh_token"
        REFRESH_ENDPOINT : "https://${local.github_enterprise_server_host}/login/oauth/access_token"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
        "GitHub Organization" = local.github_organization
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # Path params: `{ORG}`/`{OWNER}` = first github_organization; `{REPO}` = github_example_repository;
      # `{ENTERPRISE_SERVER_VERSION}` = github_enterprise_server_version (default v3);
      # `{TEAM_SLUG}` from GET .../orgs/{ORG}/teams; `{ISSUE_NUMBER}`/`{PULL_NUMBER}` from issues/pulls lists;
      # `{REF}`/`{COMMIT_SHA}` from GET .../commits; `{COMMENT_ID}`/`{REVIEW_ID}` from matching comments/reviews lists;
      # `{USERNAME}` MUST be a reversible pseudonym (`p~...`) of a `login` from GET .../orgs/{ORG}/members.
      example_api_calls : [
        "/api/${local.github_enterprise_server_version}/orgs/${local.github_first_organization}/repos",
        "/api/${local.github_enterprise_server_version}/orgs/${local.github_first_organization}/members",
        "/api/${local.github_enterprise_server_version}/orgs/${local.github_first_organization}/teams",
        "/api/${local.github_enterprise_server_version}/orgs/${local.github_first_organization}/teams/{TEAM_SLUG}/members",
        "/api/${local.github_enterprise_server_version}/orgs/${local.github_first_organization}/audit-log",
        "/api/${local.github_enterprise_server_version}/users/{USERNAME}",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/branches",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/events",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/commits",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/commits/{REF}",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/commits/{COMMIT_SHA}/comments",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/comments/{COMMENT_ID}/reactions",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/comments",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/events",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/timeline",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/reactions",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/issues/comments/{COMMENT_ID}/reactions",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/pulls",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/reviews",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/comments",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/reviews/{REVIEW_ID}/comments",
        "/api/${local.github_enterprise_server_version}/repos/${local.github_first_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/commits",
      ]
      example_api_requests : [
        local.github_enterprise_server_graphql_example_request,
      ]
      external_token_todo : templatefile("${path.module}/docs/github/enterprise-server-instructions.tftpl", {
        github_enterprise_server_host = local.github_enterprise_server_host,
        path_to_instance_parameters   = "PSOXY_GITHUB_ENTERPRISE_SERVER_"
      })
    }
    github-non-enterprise = {
      source_kind : "github-non-enterprise",
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "github-free-team-psoxy"
      display_name : "GitHub"
      worklytics_connector_name : "GitHub Free/Professional/Team via Psoxy"
      target_host : "api.github.com"
      source_auth_strategy : "oauth2_refresh_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "PRIVATE_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock
      ],
      environment_variables : {
        GRANT_TYPE : "certificate_credentials"
        TOKEN_RESPONSE_TYPE : "GITHUB_ACCESS_TOKEN"
        REFRESH_ENDPOINT : "https://api.github.com/app/installations/${local.github_installation_id}/access_tokens"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
        "GitHub Organization" = local.github_organization
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # Path params: `{ORG}`/`{OWNER}` = github_organization; `{REPO}` = github_example_repository;
      # `{TEAM_SLUG}` from GET /orgs/{ORG}/teams; `{ISSUE_NUMBER}`/`{PULL_NUMBER}` from issues/pulls lists;
      # `{REF}`/`{COMMIT_SHA}` from GET .../commits; `{COMMENT_ID}`/`{REVIEW_ID}` from matching comments/reviews lists;
      # `{USERNAME}` MUST be a reversible pseudonym (`p~...`) of a `login` from GET /orgs/{ORG}/members.
      example_api_calls : [
        "/orgs/${local.github_organization}/repos",
        "/orgs/${local.github_organization}/members",
        "/orgs/${local.github_organization}/teams",
        "/orgs/${local.github_organization}/teams/{TEAM_SLUG}/members",
        "/users/{USERNAME}",
        "/repos/${local.github_organization}/${local.github_example_repository}/branches",
        "/repos/${local.github_organization}/${local.github_example_repository}/events",
        "/repos/${local.github_organization}/${local.github_example_repository}/commits",
        "/repos/${local.github_organization}/${local.github_example_repository}/commits/{REF}",
        "/repos/${local.github_organization}/${local.github_example_repository}/commits/{COMMIT_SHA}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/comments/{COMMENT_ID}/reactions",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/events",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/timeline",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/{ISSUE_NUMBER}/reactions",
        "/repos/${local.github_organization}/${local.github_example_repository}/issues/comments/{COMMENT_ID}/reactions",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/reviews",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/reviews/{REVIEW_ID}/comments",
        "/repos/${local.github_organization}/${local.github_example_repository}/pulls/{PULL_NUMBER}/commits",
      ]
      example_api_requests : [
        local.github_graphql_example_request,
      ]
      external_token_todo : templatefile("${path.module}/docs/github/non-enterprise-cloud-instructions.tftpl", {
        github_organization         = local.github_organization,
        path_to_instance_parameters = "PSOXY_GITHUB_NON_ENTERPRISE_"
      })
    }
    gong-metrics = {
      source_kind : "gong-metrics",
      availability : "beta",
      enable_by_default : false,
      worklytics_connector_id : "gong-metrics-psoxy"
      display_name : "Gong"
      worklytics_connector_name : "Gong Metrics via Psoxy"
      target_host : "${local.gong_instance_subdomain}.api.gong.io"
      source_auth_strategy : "oauth2_refresh_token"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "REFRESH_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true # not really, but simpler this way; and some may want it treated as sensitive, since would be req'd to brute-force app tokens or something
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {
        GRANT_TYPE : "refresh_token_via_query_parameter"
        REFRESH_ENDPOINT : "https://app.gong.io/oauth2/generate-customer-token"
        USE_SHARED_TOKEN : "TRUE"
      }
      example_api_requests : [
        {
          method = "GET"
          path   = "/v2/users"
        },
        {
          method       = "POST"
          path         = "/v2/stats/activity/aggregate"
          content_type = "application/json"
          body = jsonencode({
            filter = {
              fromDateTime = formatdate("YYYY-MM-DD'T'hh:mm:ssZ", timeadd(var.example_api_calls_sample_date, "-720h"))
              toDateTime   = formatdate("YYYY-MM-DD'T'hh:mm:ssZ", var.example_api_calls_sample_date)
            }
          })
        }
      ]
      external_token_todo : templatefile("${path.module}/docs/gong/metrics.tftpl", {
        path_to_instance_parameters = "PSOXY_GONG_METRICS_"
      })
    }
    salesforce = {
      source_kind : "salesforce",
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "salesforce-psoxy"
      display_name : "Salesforce"
      worklytics_connector_name : "Salesforce via Psoxy"
      target_host : local.salesforce_domain
      source_auth_strategy : "oauth2_refresh_token"
      environment_variables : {
        GRANT_TYPE : "client_credentials"
        CREDENTIALS_FLOW : "client_secret"
        REFRESH_ENDPOINT : "https://${local.salesforce_domain}/services/oauth2/token"
        ACCESS_TOKEN_CACHEABLE : "true",
        USE_SHARED_TOKEN : "TRUE"
      }
      secured_variables : [
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
      ]
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{ANY_ACCOUNT_ID}`: any Salesforce Account Id (connector_settings.salesforce_example_account_id). Used only for example calls.
      example_api_calls : [
        "/services/data/v64.0/sobjects/Account/describe",
        "/services/data/v64.0/sobjects/User/describe",
        "/services/data/v64.0/sobjects/Task/describe",
        "/services/data/v64.0/sobjects/Event/describe",
        "/services/data/v64.0/composite/sobjects/Account?ids=${local.salesforce_example_account_id}&fields=Id,Name",
        "/services/data/v64.0/query?q=SELECT+Id,Email,IsActive+FROM+User+WHERE+LastModifiedDate+%3E%3D+${urlencode(timeadd(var.example_api_calls_sample_date, "-72h"))}+AND+LastModifiedDate+%3C+${urlencode(var.example_api_calls_sample_date)}+ORDER+BY+LastModifiedDate+DESC+NULLS+LAST",
        "/services/data/v64.0/query?q=SELECT+Id,Name+FROM+Account+WHERE+LastModifiedDate+%3E%3D+${urlencode(timeadd(var.example_api_calls_sample_date, "-72h"))}+AND+LastModifiedDate+%3C+${urlencode(var.example_api_calls_sample_date)}+ORDER+BY+LastModifiedDate+DESC+NULLS+LAST",
        "/services/data/v64.0/queryAll?q=SELECT+Id,AccountId,WhoId+FROM+Task+WHERE+LastModifiedDate+%3E%3D+${urlencode(timeadd(var.example_api_calls_sample_date, "-72h"))}+AND+LastModifiedDate+%3C+${urlencode(var.example_api_calls_sample_date)}+ORDER+BY+LastModifiedDate+DESC+NULLS+LAST",
        "/services/data/v64.0/queryAll?q=SELECT+Id,AccountId,WhoId+FROM+Event+WHERE+LastModifiedDate+%3E%3D+${urlencode(timeadd(var.example_api_calls_sample_date, "-72h"))}+AND+LastModifiedDate+%3C+${urlencode(var.example_api_calls_sample_date)}+ORDER+BY+LastModifiedDate+DESC+NULLS+LAST"
      ]
      example_api_requests : [
        {
          method       = "POST"
          path         = "/services/data/v64.0/composite"
          content_type = "application/json"
          body = jsonencode({
            compositeRequest = [
              {
                method      = "GET"
                url         = "/services/data/v64.0/sobjects/Account/${local.salesforce_example_account_id}?fields=Id,Name"
                referenceId = "account"
              }
            ]
          })
        }
      ]
      external_token_todo : <<EOT
  Before running the example, you have to populate the following variables in terraform:
  - `salesforce_domain`. This is the [domain](https://help.salesforce.com/s/articleView?id=sf.faq_domain_name_what.htm&type=5) your instance is using.
  - `salesforce_example_account_id`: An Account Id (`{ANY_ACCOUNT_ID}`) used only in example test calls (`GET .../composite/sobjects/Account?ids={ANY_ACCOUNT_ID}`).

  1. Create a [Salesforce local external client app](https://help.salesforce.com/s/articleView?id=xcloud.create_a_local_external_client_app.htm&type=5):
     - The app is only used within your own Salesforce org, so its "Distribution State" MUST be Local
     - Ensure "Enable OAuth" is checked
     - "Callback URL" MUST be filled; can be anything as not required in this flow, but required to be set by Salesforce. Something dummy like `http://localhost` will work
     - Select following OAuth scopes:
      - Manage user data via APIs (`api`)
      - Access Connect REST API resources (`chatter_api`)
      - Access content resources (`content`)
      - Perform ANSI SQL queries on Customer Data Platform data (`cdp_query_api`)
     - Perform requests at any time (`refresh_token`, `offline_access`) is NOT required: the proxy uses the Client Credentials flow
       and only stores a short-lived access token. No refresh token is requested or stored.

     Apart from Salesforce instructions above, please review the following:

     - Application MUST be marked with "Enable Client Credentials Flow"
     - You MUST assign a user for Client Credentials. A user with a valid `Salesforce License` should be enough. Also, user should have a [Permission Set](https://help.salesforce.com/s/articleView?id=platform.perm_sets_overview.htm&type=5) with following permissions:
       - `Access Activities`: For reading Tasks, Events, Calendar and Emails.
       - `View All Users`: For reading Users information.
     - In the "Security" section, leave the required controls checked (PKCE, Refresh Token Rotation, Idle Refresh Token TTL of 30 days).
       They do not affect the proxy, as it does not use refresh tokens.

  2. Once created, edit the application.
     - In Policies tab, ensure "Enable Client Credentials Flow" is checked with the user assigned.
     - In Settings, `OAuth Settings` > `Security`, check "Enforce Refresh Token IP Allowlist" (no IP address is needed, as the proxy
       never requests a refresh token) and click `Confirm` in the "Confirm and Lock Security Controls" dialog.
     - In Settings, go to `OAuth Settings` and click on `Consumer Key and Consumer Secret` link to get the values required for the next step.
  3. Update the content of `PSOXY_SALESFORCE_CLIENT_ID` from Consumer Key	and `PSOXY_SALESFORCE_CLIENT_SECRET` from Consumer Secret
  4. Finally, we recommend to run `test-salesforce` script with all the queries in the example to ensure the expected information covered by rules can be obtained from Salesforce API.
     Some test calls may fail with a 400 (bad request) response. That is something expected if parameters requested on the query are not available (for example, running a SOQL query
     with fields that are NOT present in your model will force a 400 response from Salesforce API). If that is the case, a double check in the function logs can be done to ensure
     that this is the actual error happening, you should see an error like the following one:
     ```json
     WARNING: Source API Error [{
    "message": "\nLastModifiedById,NumberOfEmployees,OwnerId,Ownership,ParentId,Rating,Sic,Type\n
               ^\nERROR at Row:1:Column:136\nNo such column 'Ownership' on entity 'Account'. If you are attempting to use a custom field, be sure to append the '__c' after the custom field name. Please reference your WSDL or the describe call for the appropriate names.",
    "errorCode": "INVALID_FIELD"
     }]
     ```
     In that case, removing from the query the fields LastModifiedById,NumberOfEmployees,OwnerId,Ownership,ParentId,Rating,Sic,Type will fix the issues.

     However, if running any of the queries you receive a 401/403/500/512. A 401/403 it might be related to some misconfiguration in the Salesforce Application due lack of permissions;
     a 500/512 it could be related to missing parameter in the function configuration (for example, a missing value for `salesforce_domain` variable in your terraform vars)
EOT
    }
    # https://api.slack.com/methods/admin.analytics.getFile
    slack-analytics = {
      source_kind : "slack-analytics",
      availability : "alpha",
      enable_by_default : false
      worklytics_connector_id : "slack-analytics-psoxy"
      worklytics_connector_name : "Slack Analytics via Psoxy"
      display_name : "Slack Analytics via Psoxy"
      target_host : "www.slack.com"
      source_auth_strategy : "oauth2_access_token"
      oauth_scopes_needed : [
        "admin.analytics:read",
      ]
      enable_async_processing : true
      environment_variables : {
        # Opt out of the default (follow 3xx). Slack Analytics issues Location URLs that the
        # async intercept path should GET without source auth; do not change the global default.
        FOLLOW_REDIRECTS : "FALSE"
      }
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
      ]
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{CHANNEL_ID}`: a Slack channel id from GET /api/admin.analytics.getFile?type=public_channel&metadata_only=true (or any public channel id).
      example_api_calls : [
        "/api/admin.analytics.getFile?type=member&date=${urlencode(formatdate("YYYY-MM-DD", var.example_api_calls_sample_date))}",
        "/api/admin.analytics.getFile?type=public_channel&metadata_only=true",
        "/api/admin.analytics.messages.metadata?channel={CHANNEL_ID}&limit=100",
        "/api/admin.analytics.messages.activity?channel={CHANNEL_ID}&limit=50",
      ]
      instructions_template = "${path.module}/docs/slack/analytics/instructions.tftpl"
      external_token_todo : templatefile("${path.module}/docs/slack/analytics/instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_SLACK_ANALYTICS_"
      })
    }
    slack-discovery-api = {
      source_kind : "slack"
      availability : "ga",
      enable_by_default : false,
      worklytics_connector_id : "slack-discovery-api-psoxy",
      worklytics_connector_name : "Slack via Psoxy",
      display_name : "Slack via Discovery API"
      target_host : "www.slack.com"
      source_auth_strategy : "oauth2_access_token"
      oauth_scopes_needed : [
        "discovery:read",
      ]
      environment_variables : {}
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
      ]
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{WORKSPACE_ID}`: a workspace/team id from GET /api/discovery.enterprise.info (`.enterprise.teams[].id`).
      # `{CHANNEL_ID}`: a channel id from GET /api/discovery.conversations.list (`.channels[].id`).
      # `{USER_ID}`: a user id from GET /api/discovery.users.list (`.users[].id`); required by discovery.user.conversations.
      example_api_calls : [
        "/api/discovery.enterprise.info?include_deleted=false&limit=5",
        "/api/discovery.conversations.list?limit=10",
        "/api/discovery.conversations.info?team={WORKSPACE_ID}&channel={CHANNEL_ID}",
        "/api/discovery.conversations.recent?limit=10",
        "/api/discovery.conversations.history?reactions=1&team={WORKSPACE_ID}&channel={CHANNEL_ID}&limit=10",
        "/api/discovery.users.list?limit=5",
        "/api/discovery.user.conversations?user={USER_ID}&limit=10",
      ]
      external_token_todo : templatefile("${path.module}/docs/slack/discovery-api/instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_SLACK_DISCOVERY_API_"
      })
      instructions_template = "${path.module}/docs/slack/discovery-api/instructions.tftpl"
    }
    windsurf = {
      source_kind : "windsurf"
      availability : "deprecated",
      enable_by_default : false
      worklytics_connector_id : "windsurf-psoxy"
      display_name : "Windsurf",
      worklytics_connector_name : "Windsurf via Psoxy"
      target_host : "server.codeium.com"
      source_auth_strategy : "windsurf_service_key"
      secured_variables : [
        {
          name : "SERVICE_KEY"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ]
      example_api_requests : [
        {
          method : "POST"
          path : "/api/v1/UserPageAnalytics"
        }
      ],
      external_token_todo : templatefile("${path.module}/docs/windsurf/instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_WINDSURF_"
      })
      instructions_template = "${path.module}/docs/windsurf/instructions.tftpl"
    }
    zoom = {
      source_kind : "zoom"
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "zoom-psoxy"
      display_name : "Zoom"
      worklytics_connector_name : "Zoom via Psoxy"
      source_auth_strategy : "oauth2_refresh_token"
      target_host : "api.zoom.us"
      environment_variables : {
        GRANT_TYPE : "account_credentials"
        REFRESH_ENDPOINT : "https://zoom.us/oauth/token"
        USE_SHARED_TOKEN : "TRUE"
      }
      secured_variables : [
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
          description : "Client Secret of the Zoom 'Server-to-Server' OAuth App used by the Connector to retrieve Zoom data.  Value should be obtained from your Zoom admin."
        },
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : false # zoom renders in clear in console
          value_managed_by_tf : false
          description : "Client ID of the Zoom 'Server-to-Server' OAuth App used by the Connector to retrieve Zoom data. Value should be obtained from your Zoom admin."
        },
        {
          name : "ACCOUNT_ID"
          writable : false
          sensitive : false # zoom renders in clear in console
          value_managed_by_tf : false
          description : "Account ID of the Zoom tenant from which the Connector will retrieve Zoom data. Value should be obtained from your Zoom admin."
        },
        {
          name : "ACCESS_TOKEN"
          writable : true # access token
          sensitive : true
          value_managed_by_tf : false
          description : "Short-lived oauth access_token. Filled by Proxy instance."
        },
        local.standard_config_values.oauth_refresh_token_lock,
      ],
      reserved_concurrent_executions : null # 1
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{USER_ID}`: a Zoom user id from GET /v2/users (`.users[].id`).
      # `{MEETING_ID}`: a numeric meeting id from GET /v2/users/{USER_ID}/meetings, or a past-meeting
      # instance UUID from GET /v2/past_meetings/{MEETING_ID}/instances (required for /meeting_summary).
      example_api_calls : [
        "/v2/users",
        "/v2/users/{USER_ID}/meetings",
        "/v2/users/{USER_ID}/recordings",
        "/v2/meetings/{MEETING_ID}",
        "/v2/meetings/{MEETING_ID}/meeting_summary",
        "/v2/past_meetings/{MEETING_ID}",
        "/v2/past_meetings/{MEETING_ID}/instances",
        "/v2/past_meetings/{MEETING_ID}/participants",
        "/v2/report/users/{USER_ID}/meetings",
        "/v2/report/meetings/{MEETING_ID}/participants"
      ],
      external_token_todo : <<EOT
## Zoom Setup
The Zoom connector through Psoxy requires a Custom Managed App on the Zoom Marketplace. This app may
be left in development mode; it does not need to be published.

1. Go to https://marketplace.zoom.us/develop/create and create an app of type "Server to Server
   OAuth" for creating a server-to-server app.

2. After creation, it will show the App Credentials.

   Copy the following values:

   - `Account ID`
   - `Client ID`
   - `Client Secret`

   Share them with the AWS/GCP administrator, who should fill them in your host platform's secret
   manager (AWS Systems Manager Parameter Store / GCP Secret Manager) for use by the proxy when
   authenticating with the Zoom API:

   - `Account ID` --> `PSOXY_ZOOM_ACCOUNT_ID`
   - `Client ID` --> `PSOXY_ZOOM_CLIENT_ID`
   - `Client Secret` --> `PSOXY_ZOOM_CLIENT_SECRET`

   NOTE: Anytime the _Client Secret_ is regenerated it needs to be updated in the Proxy too. NOTE:
   _Client Secret_ should be handled according to your organization's security policies for API
   keys/secrets as, in combination with the above, allows access to your organization's data.

3. Fill the 'Information' section. Zoom requires company name, developer name, and developer email
   to activate the app.

4. No changes are needed in the 'Features' section. Continue.

5. Fill the scopes section clicking on `+ Add Scopes` and adding the following:

    * `meeting:read:past_meeting:admin`
    * `meeting:read:meeting:admin`
    * `meeting:read:list_past_participants:admin`
    * `meeting:read:list_past_instances:admin`
    * `meeting:read:list_meetings:admin`
    * `meeting:read:participant:admin`
    * `meeting:read:summary:admin`
    * `cloud_recording:read:list_user_recordings:admin`
    * `report:read:list_meeting_participants:admin`
    * `report:read:meeting:admin`
    * `report:read:user:admin`
    * `user:read:user:admin`
    * `user:read:list_users:admin`
    * `user:read:settings:admin`

  Once the scopes are added, click on `Done` and then `Continue`.

6. Activate the app

EOT
    },
    dropbox-business = {
      source_kind : "dropbox-business"
      availability : "deprecated",
      enable_by_default : false
      worklytics_connector_id : "dropbox-business-log-psoxy"
      target_host : "api.dropboxapi.com"
      source_auth_strategy : "oauth2_refresh_token"
      display_name : "Dropbox Business"
      worklytics_connector_name : "Dropbox Business via Psoxy"
      secured_variables : [
        {
          name : "REFRESH_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "ACCESS_TOKEN"
          writable : true # access token
          sensitive : true
          value_managed_by_tf : false
          description : "Short-lived oauth access_token. Filled by Proxy instance."
        },
      ],
      environment_variables : {
        GRANT_TYPE : "refresh_token"
        REFRESH_ENDPOINT : "https://api.dropboxapi.com/oauth2/token"
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # Dropbox Business endpoints are POST. `/2/team/groups/list` is NOT allowed; use `/2/team/groups/members/list`.
      # `{FILE_PATH}`: a file path from POST /2/files/list_folder (`path_display` of an entry with `".tag": "file"`). Required by list_revisions; `/` is a folder and will fail.
      example_api_requests : [
        {
          method       = "POST"
          path         = "/2/team/members/list_v2"
          content_type = "application/json"
          body         = jsonencode({})
        },
        {
          method       = "POST"
          path         = "/2/team/groups/members/list"
          content_type = "application/json"
          body         = jsonencode({})
        },
        {
          method       = "POST"
          path         = "/2/team_log/get_events"
          content_type = "application/json"
          body         = jsonencode({})
        },
        {
          method       = "POST"
          path         = "/2/files/list_folder"
          content_type = "application/json"
          body = jsonencode({
            path = ""
          })
        },
        {
          method       = "POST"
          path         = "/2/files/list_revisions"
          content_type = "application/json"
          body = jsonencode({
            path = "{FILE_PATH}"
          })
        },
      ]
      external_token_todo : <<EOT
Dropbox connector through Psoxy requires a Dropbox Application created in Dropbox Console. The application
does not require to be public, and it needs to have the following scopes to support
all the operations for the connector:

- members.read: member listing
- events.read: event listing
- groups.read: group listing

1. Go to https://www.dropbox.com/apps and Build an App
2. Then go https://www.dropbox.com/developers to enter in `App Console` to configure your app
3. Now you are in the app, go to `Permissions` and mark all the scopes described before. NOTE: Probably in the UI will mark you more required permissions automatically (like *account_info_read*.) Just mark the ones
   described and the UI will ask you to include required.
4. On settings, you could access to `App key` and `App secret`. You can create an access token here, but with limited
   expiration. We need to create a long-lived token, so edit the following URL with your `App key` and paste it into the
   browser:

   `https://www.dropbox.com/oauth2/authorize?client_id=<APP_KEY>&token_access_type=offline&response_type=code`

   That will return an `Authorization Code` that you have to paste.
   **NOTE** This `Authorization Code` if for a one single use; if expired or used you will need to get it again pasting
   the
   URL in the browser.
5. Now, replace the values in following URL and run it from command line in your terminal. Replace `Authorization Code`
   , `App key`
   and `App secret` in the placeholders:

   `curl https://api.dropbox.com/oauth2/token -d code=<AUTHORIZATION_CODE> -d grant_type=authorization_code -u <APP_KEY>:<APP_SECRET>`
6. After running that command, if successful you will see a [JSON response](https://www.dropbox.com/developers/documentation/http/documentation#oauth2-authorize) like this:

```json
{
  "access_token": "some short live access token",
  "token_type": "bearer",
  "expires_in": 14399,
  "refresh_token": "some long live token we are going to use",
  "scope": "account_info.read events.read files.metadata.read groups.read members.read team_data.governance.read team_data.governance.write team_data.member",
  "uid": "",
  "team_id": "some team id"
}
```
7. Finally set following variables in AWS System Manager parameters store / GCP Cloud Secrets (if default implementation):
  - `PSOXY_DROPBOX_BUSINESS_REFRESH_TOKEN` secret variable with value of `refresh_token` received in previous response
  - `PSOXY_DROPBOX_BUSINESS_CLIENT_ID` with `App key` value.
  - `PSOXY_DROPBOX_BUSINESS_CLIENT_SECRET` with `App secret` value.

EOT
    },
    # GA - uses Atlassian OAuth 2.0 credentials for service accounts (2LO/`client_credentials`); see
    # https://support.atlassian.com/user-management/docs/create-oauth-2-0-credential-for-service-accounts/
    # No refresh token, no interactive browser consent, and (per Atlassian's docs) no stated
    # expiration on the `CLIENT_SECRET` itself. Recommended for new connections; shares
    # `worklytics_connector_id`/rules/example calls with the deprecated `confluence-cloud` below, so
    # it deep-links to the same Worklytics-side connector definition.
    confluence-cloud-service-account = {
      source_kind : "confluence"
      availability : "beta"
      enable_by_default : false
      worklytics_connector_id : "confluence-cloud-psoxy"
      target_host : "api.atlassian.com"
      source_auth_strategy : "oauth2_refresh_token"
      display_name : "Confluence Cloud (Service Account)"
      worklytics_connector_name : "Confluence Cloud via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true # not really, but simpler this way; and some may want it treated as sensitive, since would be req'd to brute-force app tokens or something
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {
        GRANT_TYPE : "client_credentials"
        CREDENTIALS_FLOW : "client_secret"
        REFRESH_ENDPOINT : "https://auth.atlassian.com/oauth/token"
        ACCESS_TOKEN_CACHEABLE : "true"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{CLOUD_ID}`: Confluence Cloud id from GET /oauth/token/accessible-resources (connector_settings.confluence_example_cloud_id).
      # `{GROUP_ID}`: a group id from GET .../wiki/rest/api/group (connector_settings.confluence_example_group_id).
      # `{ATTACHMENT_ID}`: an attachment id (YAML path param is `{pageId}` on the attachments versions route).
      # `{BLOGPOST_ID}`: a blogpost id. `{PAGE_ID}`: a page id. `{COMMENT_ID}`: a footer- or inline-comment id.
      # `{CUSTOM_CONTENT_ID}`: a custom-content id.
      example_api_calls : [
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/rest/api/group",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/rest/api/group/${local.confluence_example_group_id}/membersByGroupId",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/rest/api/content/search?cql=lastmodified>=${formatdate("YYYY-MM-DD", timeadd(var.example_api_calls_sample_date, "-720h"))}%20AND%20lastmodified<=${formatdate("YYYY-MM-DD", var.example_api_calls_sample_date)}&limit=30&expand=body.atlas_doc_format,ancestors,version,history,history.previousVersion&includeArchivedSpaces=true",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/spaces",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/attachments/{ATTACHMENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/blogposts/{BLOGPOST_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/pages/{PAGE_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/custom-content/{CUSTOM_CONTENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/footer-comments/{COMMENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/inline-comments/{COMMENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/tasks",
        "/oauth/token/accessible-resources", # obtain Confluence Cloud ID from here
      ],
      external_token_todo : templatefile("${path.module}/docs/atlassian/confluence-service-account-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_CONFLUENCE_CLOUD_SERVICE_ACCOUNT"
      })
    }
    # DEPRECATED - to be removed (or have its auth scheme replaced) in the next major version; see
    # CHANGELOG. Uses a user-delegated OAuth 2.0 (3LO) `refresh_token`, which requires re-authorizing
    # at least annually (Atlassian caps a 3LO "token family" at a 1-year max lifetime). New
    # connections should use `confluence-cloud-service-account` above instead.
    confluence-cloud = {
      source_kind : "confluence"
      availability : "deprecated"
      enable_by_default : false
      worklytics_connector_id : "confluence-cloud-psoxy"
      target_host : "api.atlassian.com"
      source_auth_strategy : "oauth2_refresh_token"
      display_name : "(Deprecated, use Confluence Cloud (Service Account) instead) Confluence Cloud"
      worklytics_connector_name : "Confluence Cloud via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "REFRESH_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true # not really, but simpler this way; and some may want it treated as sensitive, since would be req'd to brute-force app tokens or something
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {
        GRANT_TYPE : "refresh_token"
        REFRESH_ENDPOINT : "https://auth.atlassian.com/oauth/token"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{CLOUD_ID}`: Confluence Cloud id from GET /oauth/token/accessible-resources (connector_settings.confluence_example_cloud_id).
      # `{GROUP_ID}`: a group id from GET .../wiki/rest/api/group (connector_settings.confluence_example_group_id).
      # `{ATTACHMENT_ID}`: an attachment id (YAML path param is `{pageId}` on the attachments versions route).
      # `{BLOGPOST_ID}`: a blogpost id. `{PAGE_ID}`: a page id. `{COMMENT_ID}`: a footer- or inline-comment id.
      # `{CUSTOM_CONTENT_ID}`: a custom-content id.
      example_api_calls : [
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/rest/api/group",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/rest/api/group/${local.confluence_example_group_id}/membersByGroupId",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/rest/api/content/search?cql=lastmodified>=${formatdate("YYYY-MM-DD", timeadd(var.example_api_calls_sample_date, "-720h"))}%20AND%20lastmodified<=${formatdate("YYYY-MM-DD", var.example_api_calls_sample_date)}&limit=30&expand=body.atlas_doc_format,ancestors,version,history,history.previousVersion&includeArchivedSpaces=true",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/spaces",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/attachments/{ATTACHMENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/blogposts/{BLOGPOST_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/pages/{PAGE_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/custom-content/{CUSTOM_CONTENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/footer-comments/{COMMENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/inline-comments/{COMMENT_ID}/versions",
        "/ex/confluence/${local.confluence_example_cloud_id}/wiki/api/v2/tasks",
        "/oauth/token/accessible-resources", # obtain Confluence Cloud ID from here
      ],
      external_token_todo : templatefile("${path.module}/docs/atlassian/confluence-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_CONFLUENCE_CLOUD"
      })
    }
    jira-server = {
      source_kind : "jira-server"
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "jira-server-psoxy"
      target_host : local.jira_server_url
      source_auth_strategy : "oauth2_access_token"
      display_name : "Jira Data Center"
      worklytics_connector_name : "Jira Server REST API via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        },
      ],
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{ISSUE_ID}`: a Jira issue key or id (connector_settings.jira_example_issue_id), e.g. ETV-12.
      # `{API_VERSION}`: `2` or `latest` (both are allowed).
      example_api_calls : [
        "/rest/api/2/search?maxResults=25",
        "/rest/api/2/issue/${local.jira_example_issue_id}",
        "/rest/api/2/issue/${local.jira_example_issue_id}/comment?maxResults=25",
        "/rest/api/2/issue/${local.jira_example_issue_id}/worklog?maxResults=25",
        "/rest/api/2/project?maxResults=25",
        "/rest/api/2/user/search?username=.&maxResults=25",
        "/rest/api/latest/search?maxResults=25",
        "/rest/api/latest/issue/${local.jira_example_issue_id}",
        "/rest/api/latest/issue/${local.jira_example_issue_id}/comment?maxResults=25",
        "/rest/api/latest/issue/${local.jira_example_issue_id}/worklog?maxResults=25",
        "/rest/api/latest/project?maxResults=25",
        "/rest/api/latest/user/search?username=.&maxResults=25",
      ],
      external_token_todo : templatefile("${path.module}/docs/atlassian/jira-server-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_JIRA_SERVER"
      })
    }
    # GA - uses Atlassian OAuth 2.0 credentials for service accounts (2LO/`client_credentials`); see
    # https://support.atlassian.com/user-management/docs/create-oauth-2-0-credential-for-service-accounts/
    # No refresh token, no interactive browser consent, and (per Atlassian's docs) no stated
    # expiration on the `CLIENT_SECRET` itself. Recommended for new connections; shares
    # `worklytics_connector_id`/rules/example calls with the deprecated `jira-cloud` below, so it
    # deep-links to the same Worklytics-side connector definition.
    jira-cloud-service-account = {
      source_kind : "jira-cloud"
      availability : "ga"
      enable_by_default : false
      worklytics_connector_id : "jira-cloud-psoxy"
      target_host : "api.atlassian.com"
      source_auth_strategy : "oauth2_refresh_token"
      display_name : "Jira REST API (Service Account)"
      worklytics_connector_name : "Jira REST API via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true # not really, but simpler this way; and some may want it treated as sensitive, since would be req'd to brute-force app tokens or something
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {
        GRANT_TYPE : "client_credentials"
        CREDENTIALS_FLOW : "client_secret"
        REFRESH_ENDPOINT : "https://auth.atlassian.com/oauth/token"
        ACCESS_TOKEN_CACHEABLE : "true"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{CLOUD_ID}`: Jira Cloud id from GET /oauth/token/accessible-resources (connector_settings.jira_cloud_id).
      # `{ISSUE_ID}`: a Jira issue key or id (connector_settings.jira_example_issue_id), e.g. ETV-12.
      # `{GROUP_ID}`: a group id from GET .../group/bulk (query param on /group/member).
      example_api_calls : [
        "/oauth/token/accessible-resources", # obtain Atlassian Cloud ID from here
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/users",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/group/bulk",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/group/member?groupId={GROUP_ID}&maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/search/jql?jql=updated>=-30d&maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}/changelog?maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}/comment?maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}/worklog?maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/project/search?maxResults=25",
      ],
      external_token_todo : templatefile("${path.module}/docs/atlassian/jira-cloud-service-account-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_JIRA_CLOUD_SERVICE_ACCOUNT"
      })
    }
    # DEPRECATED - to be removed (or have its auth scheme replaced) in the next major version; see
    # CHANGELOG. Uses a user-delegated OAuth 2.0 (3LO) `refresh_token`, which requires re-authorizing
    # at least annually (Atlassian caps a 3LO "token family" at a 1-year max lifetime). New
    # connections should use `jira-cloud-service-account` above instead.
    jira-cloud = {
      source_kind : "jira-cloud"
      availability : "deprecated"
      enable_by_default : false
      worklytics_connector_id : "jira-cloud-psoxy"
      target_host : "api.atlassian.com"
      source_auth_strategy : "oauth2_refresh_token"
      display_name : "(Deprecated, use Jira Cloud (Service Account) instead) Jira REST API"
      worklytics_connector_name : "Jira REST API via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        {
          name : "REFRESH_TOKEN"
          writable : true
          sensitive : true
          value_managed_by_tf : false
        },
        local.standard_config_values.oauth_refresh_token_lock,
        {
          name : "CLIENT_ID"
          writable : false
          sensitive : true # not really, but simpler this way; and some may want it treated as sensitive, since would be req'd to brute-force app tokens or something
          value_managed_by_tf : false
        },
        {
          name : "CLIENT_SECRET"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {
        GRANT_TYPE : "refresh_token"
        REFRESH_ENDPOINT : "https://auth.atlassian.com/oauth/token"
        USE_SHARED_TOKEN : "TRUE"
      }
      settings_to_provide = {
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{CLOUD_ID}`: Jira Cloud id from GET /oauth/token/accessible-resources (connector_settings.jira_cloud_id).
      # `{ISSUE_ID}`: a Jira issue key or id (connector_settings.jira_example_issue_id), e.g. ETV-12.
      # `{GROUP_ID}`: a group id from GET .../group/bulk (query param on /group/member).
      example_api_calls : [
        "/oauth/token/accessible-resources", # obtain Atlassian Cloud ID from here
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/users",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/group/bulk",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/group/member?groupId={GROUP_ID}&maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/search/jql?jql=updated>=-30d&maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}/changelog?maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}/comment?maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/issue/${local.jira_example_issue_id}/worklog?maxResults=25",
        "/ex/jira/${local.jira_example_cloud_id}/rest/api/3/project/search?maxResults=25",
      ],
      external_token_todo : templatefile("${path.module}/docs/atlassian/jira-cloud-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_JIRA_CLOUD"
      })
    }
    atlassian-organization = {
      source_kind : "atlassian-organization"
      availability : "beta"
      enable_by_default : false
      worklytics_connector_id : "atlassian-organization-psoxy"
      target_host : "api.atlassian.com"
      source_auth_strategy : "oauth2_access_token"
      display_name : "Atlassian Organization"
      worklytics_connector_name : "Atlassian Organization Admin API via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      settings_to_provide = {
        "Atlassian Organization Id" = local.atlassian_organization_id
      }
      reserved_concurrent_executions : null
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{ORG_ID}`: Atlassian organization id (connector_settings.atlassian_organization_id).
      # `{DIRECTORY_ID}`: a directory id, or `-` for all directories (Atlassian wildcard).
      example_api_calls : [
        "/admin/v1/orgs/${local.atlassian_organization_id}/events",
        "/admin/v1/orgs/${local.atlassian_organization_id}/events-stream",
        "/admin/v2/orgs/${local.atlassian_organization_id}/directories/-/users",
      ],
      external_token_todo : templatefile("${path.module}/docs/atlassian/atlassian-organization-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_ATLASSIAN_ORGANIZATION"
      })
    }
    gitlab-cloud = {
      source_kind : "gitlab"
      rules_file : "docs/sources/gitlab/gitlab-cloud/gitlab-cloud.yaml"
      availability : "beta"
      enable_by_default : false
      worklytics_connector_id : "gitlab-psoxy"
      target_host : "gitlab.com"
      source_auth_strategy : "oauth2_access_token"
      display_name : "GitLab"
      worklytics_connector_name : "GitLab Cloud via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {}
      reserved_concurrent_executions : null
      enable_async_processing : false
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{GROUP_ID}`: a GitLab group id from GET /api/v4/groups (connector_settings.gitlab_example_group_id).
      # `{PROJECT_ID}`: a GitLab project id from GET /api/v4/projects (connector_settings.gitlab_example_project_id).
      # `{NAMESPACE_ID}`: same as `{GROUP_ID}` for group namespaces (`GET /api/v4/groups` `.id`, or `GET /api/v4/projects` `.namespace.id`). `/api/v4/namespaces` list is not allow-listed.
      # `{ISSUE_ID}`: a global issue id from GET /api/v4/projects/{PROJECT_ID}/issues (`.id`, not `.iid`).
      # `{MERGE_REQUEST_ID}`: a global MR id from GET /api/v4/projects/{PROJECT_ID}/merge_requests (`.id`, not `.iid`).
      # `{ISSUE_IID}`/`{MERGE_REQUEST_IID}`: project-scoped iids from those same list responses.
      # `{SHA}`: a commit SHA from GET /api/v4/projects/{PROJECT_ID}/repository/commits.
      example_api_calls : [
        "/api/v4/groups",
        "/api/v4/groups/${local.gitlab_example_group_id}/members/all",
        "/api/v4/namespaces/${local.gitlab_example_group_id}",
        "/api/v4/projects",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/branches",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/commits",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/commits/{SHA}",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/commits/{SHA}/discussions",
        "/api/v4/projects/${local.gitlab_example_project_id}/issues",
        "/api/v4/issues/{ISSUE_ID}",
        "/api/v4/projects/${local.gitlab_example_project_id}/issues/{ISSUE_IID}/notes",
        "/api/v4/projects/${local.gitlab_example_project_id}/issues/{ISSUE_IID}/resource_state_events",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests",
        "/api/v4/merge_requests/{MERGE_REQUEST_ID}",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests/{MERGE_REQUEST_IID}/commits",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests/{MERGE_REQUEST_IID}/notes",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests/{MERGE_REQUEST_IID}/resource_state_events",
        "/api/v4/projects/${local.gitlab_example_project_id}/audit_events",
      ],
      external_token_todo : templatefile("${path.module}/docs/gitlab/gitlab-cloud-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_GITLAB_CLOUD_"
      })
    }
    gitlab-managed = {
      source_kind : "gitlab"
      rules_file : "docs/sources/gitlab/gitlab-managed/gitlab-managed.yaml"
      availability : "beta"
      enable_by_default : false
      worklytics_connector_id : "gitlab-managed-psoxy"
      target_host : local.gitlab_url
      source_auth_strategy : "oauth2_access_token"
      display_name : "GitLab Self-Managed/Dedicated"
      worklytics_connector_name : "GitLab Self-Managed or Dedicated via Psoxy"
      secured_variables : [
        {
          name : "ACCESS_TOKEN"
          writable : false
          sensitive : true
          value_managed_by_tf : false
        }
      ],
      environment_variables : {}
      reserved_concurrent_executions : null
      enable_async_processing : false
      enable_side_output : false
      example_api_calls_user_to_impersonate : null
      # `{GROUP_ID}`: a GitLab group id from GET /api/v4/groups (connector_settings.gitlab_example_group_id).
      # `{PROJECT_ID}`: a GitLab project id from GET /api/v4/projects (connector_settings.gitlab_example_project_id).
      # `{USER_ID}`: a user id from GET /api/v4/users.
      # `{ISSUE_ID}`: a global issue id from GET /api/v4/projects/{PROJECT_ID}/issues (`.id`, not `.iid`).
      # `{MERGE_REQUEST_ID}`: a global MR id from GET /api/v4/projects/{PROJECT_ID}/merge_requests (`.id`, not `.iid`).
      # `{ISSUE_IID}`/`{MERGE_REQUEST_IID}`: project-scoped iids from those same list responses.
      # `{SHA}`: a commit SHA from GET /api/v4/projects/{PROJECT_ID}/repository/commits.
      example_api_calls : [
        "/api/v4/groups",
        "/api/v4/users",
        "/api/v4/users/{USER_ID}/emails",
        "/api/v4/version",
        "/api/v4/groups/${local.gitlab_example_group_id}/members/all",
        "/api/v4/projects",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/branches",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/commits",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/commits/{SHA}",
        "/api/v4/projects/${local.gitlab_example_project_id}/repository/commits/{SHA}/discussions",
        "/api/v4/projects/${local.gitlab_example_project_id}/issues",
        "/api/v4/issues/{ISSUE_ID}",
        "/api/v4/projects/${local.gitlab_example_project_id}/issues/{ISSUE_IID}/notes",
        "/api/v4/projects/${local.gitlab_example_project_id}/issues/{ISSUE_IID}/resource_state_events",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests",
        "/api/v4/merge_requests/{MERGE_REQUEST_ID}",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests/{MERGE_REQUEST_IID}/commits",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests/{MERGE_REQUEST_IID}/notes",
        "/api/v4/projects/${local.gitlab_example_project_id}/merge_requests/{MERGE_REQUEST_IID}/resource_state_events",
        "/api/v4/projects/${local.gitlab_example_project_id}/audit_events",
      ],
      external_token_todo : templatefile("${path.module}/docs/gitlab/gitlab-managed-instructions.tftpl", {
        path_to_instance_parameters = "PSOXY_GITLAB_MANAGED_",
        gitlab_url                  = local.gitlab_url
      })
    }
  }

  bulk_connectors = {
    "badge" = {
      source_kind               = "badge"
      availability              = "ga"
      enable_by_default         = false
      worklytics_connector_id   = "bulk-import-psoxy",
      worklytics_connector_name = "Bulk Data Import via Psoxy"
      rules = {
        columnsToRedact = []
        columnsToPseudonymize = [
          "EMPLOYEE_ID", # primary key
          # "employee_email", # if exists
        ]
      }
      settings_to_provide = {
        "Parser" = "badge"
      }
      example_file = "docs/sources/badge/badge-example.csv"
    }
    "gemini-usage" = {
      source_kind               = "gemini"
      availability              = "deprecated"
      enable_by_default         = false
      worklytics_connector_id   = "bulk-import-psoxy",
      worklytics_connector_name = "Bulk Data Import via Psoxy"
      rules = {
        columnsToRedact = []
        columnsToPseudonymize = [
          "Email"
        ]
      }
      settings_to_provide = {
        "Parser" = "gemini-usage"
      }
      example_file          = "docs/sources/google-workspace/gemini-usage/example.csv"
      instructions_template = "${path.module}/docs/gemini-usage/instructions.tftpl"
    }
    "hris" = {
      source_kind               = "hris"
      availability              = "ga"
      enable_by_default         = true
      worklytics_connector_id   = "hris-import-psoxy"
      worklytics_connector_name = "HRIS Data Import via Psoxy"
      rules = {
        columnsToRedact = []
        columnsToPseudonymize = [
          "EMPLOYEE_ID",    # primary key
          "EMPLOYEE_EMAIL", # for linking to other data sources
          "MANAGER_ID",     # should match to employee_id
        ]
        columnsToPseudonymizeIfPresent = [
          "MANAGER_EMAIL"
        ]
      }
      settings_to_provide = {
        "Parser" = "EMPLOYEE_SNAPSHOT"
      }
      example_file = "docs/sources/hris/hris-example.csv"
    }
    "metrics" = {
      source_kind               = "metrics"
      availability              = "beta"
      enable_by_default         = false
      worklytics_connector_id   = "metrics-import-psoxy",
      worklytics_connector_name = "Metrics via Psoxy"
      rules = {
        columnsToPseudonymizeIfPresent = [
          "EMPLOYEE_ID",
          "EMPLOYEE_EMAIL",
        ]
      }
      settings_to_provide = {
      }
      example_file = "docs/sources/metrics/metrics-example.csv"
    }
    "survey" = {
      worklytics_connector_id   = "survey-import-psoxy"
      availability              = "ga"
      enable_by_default         = false
      source_kind               = "survey"
      worklytics_connector_name = "Survey Data Import via Psoxy"
      rules = {
        columnsToRedact = []
        columnsToPseudonymize = [
          "EMPLOYEE_ID", # primary key; transform FAILS if not present
        ]
        columnsToPseudonymizeIfPresent = [
          "EMPLOYEE_EMAIL" # just in case sent
        ]
      }
      example_file = "docs/sources/survey/survey-example.csv"
    }
    "qualtrics" = {
      source_kind               = "qualtrics"
      availability              = "beta"
      enable_by_default         = false
      worklytics_connector_id   = "survey-import-psoxy"
      worklytics_connector_name = "Survey Data Import via Psoxy"
      rules = {
        columnsToRedact = []
        columnsToPseudonymize = [
          "EMPLOYEE_ID", # primary key
        ]
        columnsToPseudonymizeIfPresent = [
          "EMPLOYEE_EMAIL" # just in case sent
        ]
      }
      example_file = "docs/sources/survey/survey-example.csv"
    }
    "workdata-generic" = {
      source_kind               = "workdata-generic"
      availability              = "beta"
      enable_by_default         = false
      worklytics_connector_id   = "workdata-generic-psoxy"
      worklytics_connector_name = "Workplace Metadata via Psoxy"
      rules_file                = "docs/sources/workdata-generic/workdata-generic.yaml"
      example_files = [
        "docs/sources/workdata-generic/example-bulk/original/events0.ndjson",
        "docs/sources/workdata-generic/example-bulk/original/items0.ndjson",
        "docs/sources/workdata-generic/example-bulk/original/accounts0.ndjson"
      ]
    }
    "slack-ai-analytics-bulk" = {
      source_kind               = "slack-ai"
      availability              = "alpha"
      enable_by_default         = false
      worklytics_connector_id   = "slack-ai-analytics-bulk-psoxy"
      worklytics_connector_name = "Slack AI Analytics - Bulk via Psoxy"
      rules = {
        columnsToPseudonymize = [
          "USER_EMAIL",
        ]
        columnsToPseudonymizeIfPresent = [
          "USER_ID",
          "USERNAME",
        ]
        columnsToRedact = [
          "PRIMARY_OWNER_EMAIL",
          "PRIMARY_OWNER_EMAIL_DOMAIN",
          "FULL_NAME",
        ]
      }
      example_file = "docs/sources/slack/slack-ai-bulk/slack-ai-analytics-sample.csv"
    }
    "glean-customer-events-log-bulk" = {
      source_kind               = "glean"
      availability              = "beta"
      enable_by_default         = false
      worklytics_connector_id   = "glean-customer-events-log-bulk-psoxy"
      worklytics_connector_name = "Glean Customer Event Logs - Bulk via Psoxy"
      rules_file                = "docs/sources/glean/glean-customer-events-log-bulk/glean-customer-events-log-bulk.yaml"
      example_file              = "docs/sources/glean/glean-customer-events-log-bulk/example-bulk/original/sample.ndjson"
      instructions_template     = "${path.module}/docs/glean/customer-events-log-bulk-instructions.tftpl"
    }
  }

  oauth_long_access_connectors_backwards = { for k, v in local.oauth_long_access_connectors :
  k => merge(v, { example_calls : try(v.example_api_calls, []) }) }


  all_default_connectors = merge(
    local.google_workspace_sources,
    local.msft_365_connectors,
    local.oauth_long_access_connectors,
    local.bulk_connectors,
  )

  default_ga_connectors = {
    for k, v in local.all_default_connectors : k => v if(
      v.availability == "ga"
      && v.enable_by_default
      # either GWS included, or NOT a gws-connector
      && (var.include_google_workspace || !contains(keys(local.google_workspace_sources), k))
      # either MSFT include or NOT a msft-connector
      && (var.include_msft || !contains(keys(local.msft_365_connectors), k))
    )
  }

  # to expose via console
  # eg, `echo "local.available_connector_ids" | terraform console` will print this
  # used via `tools/init-tfvars.sh` script, as default values for `enabled_connectors` variable
  default_enabled_connector_ids = keys(local.default_ga_connectors)
}

# computed values filtered by enabled connectors
locals {

  # helper to compute rules_raw from a connector map entry
  # reads file content if rules_file is set and base_dir is available
  _resolve_rules_raw = {
    for k, v in local.all_default_connectors :
    k => try(v.rules_file, null) != null && var.base_dir != null ? file("${var.base_dir}${v.rules_file}") : null
  }

  # backwards-compatible for v0.4.x; remove in v0.5.x
  google_workspace_sources_backwards = { for k, v in local.google_workspace_sources :
    k => merge(v,
      { example_calls : try(v.example_api_calls, []) },
      try(local._resolve_rules_raw[k], null) != null ? { rules_raw : local._resolve_rules_raw[k], rules_file : null } : {}
    )
  }

  # backwards-compatible for v0.4.x; remove in v0.5.x
  msft_365_connectors_backwards = { for k, v in local.msft_365_connectors :
    k => merge(v,
      { example_calls : try(v.example_api_calls, []) },
      try(local._resolve_rules_raw[k], null) != null ? { rules_raw : local._resolve_rules_raw[k], rules_file : null } : {}
    )
  }

  oauth_long_access_connectors_with_rules_raw = { for k, v in local.oauth_long_access_connectors :
    k => merge(v,
      try(local._resolve_rules_raw[k], null) != null ? { rules_raw : local._resolve_rules_raw[k], rules_file : null } : {}
    )
  }

  oauth_long_access_connectors_backwards_with_rules_raw = { for k, v in local.oauth_long_access_connectors :
    k => merge(v,
      { example_calls : try(v.example_api_calls, []) },
      try(local._resolve_rules_raw[k], null) != null ? { rules_raw : local._resolve_rules_raw[k], rules_file : null } : {}
    )
  }

  bulk_connectors_with_rules_raw = { for k, v in local.bulk_connectors :
    k => merge(v,
      try(local._resolve_rules_raw[k], null) != null ? { rules_raw : local._resolve_rules_raw[k], rules_file : null } : {}
    )
  }

  enabled_google_workspace_connectors = {
    for k, v in local.google_workspace_sources_backwards : k => v if contains(var.enabled_connectors, k)
  }
  enabled_msft_365_connectors = {
    for k, v in local.msft_365_connectors_backwards : k => v if contains(var.enabled_connectors, k) && length(try(var.msft_tenant_id, "")) > 0
  }
  enabled_oauth_long_access_connectors = { for k, v in local.oauth_long_access_connectors_backwards_with_rules_raw : k => v if contains(var.enabled_connectors, k) }

  enabled_oauth_long_access_connectors_todos = { for k, v in local.enabled_oauth_long_access_connectors : k => v if v.external_token_todo != null }
  # list of pair of [(conn1, secret1), (conn1, secret2), ... (connN, secretM)]

  # NOTE: advantage of creating these, even if we expect customer to fill them manually, is that
  # will be deleted if `terraform destroy`
  enabled_oauth_secrets_to_create = distinct(flatten([
    for k, v in local.enabled_oauth_long_access_connectors : [
      for secret_var in v.secured_variables : {
        connector_name = k
        secret_name    = secret_var.name
      }
    ]
  ]))

  enabled_bulk_connectors = {
    for k, v in local.bulk_connectors_with_rules_raw : k => v if contains(var.enabled_connectors, k)
  }

  enabled_lockable_oauth_secrets_to_create = distinct(flatten([
    for k, v in local.enabled_oauth_long_access_connectors : [
      for secret_var in v.secured_variables : {
        connector_name = k
        secret_name    = secret_var.name
      } if try(secret_var.lockable, false) == true
    ]
  ]))
}

