locals {

  google_workspace_example_user = try(
    coalesce(var.google_workspace_connector_settings["example_user"]),
    coalesce(var.google_workspace_example_user, "REPLACE_WITH_EXAMPLE_USER@YOUR_COMPANY.COM")
  )
  google_workspace_example_admin = try(
    coalesce(var.google_workspace_connector_settings["example_admin"]),
    coalesce(var.google_workspace_example_admin, local.google_workspace_example_user, "REPLACE_WITH_EXAMPLE_ADMIN@YOUR_COMPANY.COM")
  )

  # How the proxy authenticates as each GWS API client (the DWD-enabled GCP SA).
  # service_account_key (default): downloaded JSON key; Java gcp_service_account_key.
  # workload_identity_federation: IAM signJwt (no user-managed key); Java gcp_iam_sign_jwt.
  # signJwt does not take an algorithm. Google signs with the managed key. RSA and ECDSA are
  # not quantum-resistant at any size, and there is no stronger choice on that API today.
  # A downloaded key below RSA-3072 or other than P-384 logs once. Those sizes are larger
  # classical keys, not quantum-resistant ones.
  gws_api_client_auth_method = try(var.google_workspace_connector_settings["api_client_auth_method"], "service_account_key")

  # tflint-ignore: terraform_unused_declarations
  validate_gws_api_client_auth_method         = contains(["service_account_key", "workload_identity_federation"], local.gws_api_client_auth_method)
  validate_gws_api_client_auth_method_message = "google_workspace_connector_settings.api_client_auth_method must be service_account_key or workload_identity_federation."
  validate_gws_api_client_auth_method_check = regex(
    "^${local.validate_gws_api_client_auth_method_message}$",
    local.validate_gws_api_client_auth_method ? local.validate_gws_api_client_auth_method_message : ""
  )

  # referenced so the regex validation above is always evaluated
  gws_source_auth_strategy = (
    local.validate_gws_api_client_auth_method_check == local.validate_gws_api_client_auth_method_message &&
    local.gws_api_client_auth_method == "workload_identity_federation"
    ? "gcp_iam_sign_jwt"
    : "gcp_service_account_key"
  )

  # oauth_scopes_needed below are documented (short form, without the
  # https://www.googleapis.com/auth/ prefix) in docs/sources/google-workspace/.
  google_workspace_sources = {
    "gcal" : {
      source_kind : "gcal",
      availability : "ga",
      enable_by_default : true
      worklytics_connector_id : "gcal-psoxy",
      display_name : "Google Calendar"
      apis_consumed : [
        "calendar-json.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "www.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/calendar.readonly"
      ]
      environment_variables : {}
      enable_side_output : false
      # YAML `{accountId}` is `primary` (calendar) or `me` (settings / calendarList) here.
      example_api_calls : [
        "/calendar/v3/calendars/primary",
        "/calendar/v3/users/me/settings",
        "/calendar/v3/users/me/calendarList",
        "/calendar/v3/calendars/primary/events?maxResults=10",
        # `{EVENT_ID}` is a Calendar event id from GET .../calendars/primary/events.
        "/calendar/v3/calendars/primary/events/{EVENT_ID}"
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_user
    },
    # GDirectory connections are a PRE-REQ for gmail, gdrive, and gcal connections. remove only
    # if you plan to directly connect Directory to worklytics (without proxy). such a scenario is
    # used for customers who care primarily about pseudonymizing PII of external subjects with whom
    # they collaborate in GMail/GCal/GDrive. the Directory does not contain PII of subjects external
    # to the Google Workspace, so may be directly connected in such scenarios.
    "gdirectory" : {
      source_kind : "gdirectory",
      availability : "ga",
      enable_by_default : true
      worklytics_connector_id : "gdirectory-psoxy",
      display_name : "Google Directory"
      apis_consumed : [
        "admin.googleapis.com"
      ]
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/admin.directory.user.readonly",
        "https://www.googleapis.com/auth/admin.directory.domain.readonly",
        "https://www.googleapis.com/auth/admin.directory.group.readonly",
        "https://www.googleapis.com/auth/admin.directory.orgunit.readonly",
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "admin.googleapis.com"
      environment_variables : {}
      enable_side_output : false
      example_api_calls : [
        "/admin/directory/v1/users?customer=my_customer&maxResults=10",
        # `{USER_ID}` is a Directory user email or user id from GET .../users (YAML `{accountId}`). `{GROUP_ID}` is a group email or group id from GET .../groups. `{ORG_UNIT_PATH}` is an org-unit path from GET .../orgunits (for example `Engineering`). YAML `{customerId}` is `my_customer` here.
        "/admin/directory/v1/users/{USER_ID}",
        "/admin/directory/v1/groups?customer=my_customer&maxResults=10",
        "/admin/directory/v1/groups/{GROUP_ID}",
        "/admin/directory/v1/groups/{GROUP_ID}/members?maxResults=10",
        "/admin/directory/v1/customer/my_customer/domains",
        "/admin/directory/v1/customer/my_customer/orgunits?maxResults=10",
        "/admin/directory/v1/customer/my_customer/orgunits/{ORG_UNIT_PATH}",
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_admin
    },
    "gdrive" : {
      source_kind : "gdrive",
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "gdrive-psoxy",
      display_name : "Google Drive"
      apis_consumed : [
        "drive.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "www.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/drive.readonly"
      ],
      environment_variables : {}
      enable_side_output : false
      example_api_calls : [
        "/drive/v2/files",
        "/drive/v3/files",
        # `{FILE_ID}` is a Drive file id from GET /drive/v3/files for the impersonated user.
        "/drive/v3/files/{FILE_ID}",
        "/drive/v3/files/{FILE_ID}/permissions",
        "/drive/v3/files/{FILE_ID}/revisions"
      ],
      example_api_calls_user_to_impersonate : local.google_workspace_example_user
    },
    "gdrive-log" : {
      source_kind : "gdrive-log",
      availability : "beta",
      enable_by_default : false
      worklytics_connector_id : "gdrive-log-psoxy",
      display_name : "Google Drive Audit Log"
      apis_consumed : [
        "admin.googleapis.com",
        "drive.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      # www.googleapis.com serves both the Admin SDK Reports API and the Drive API
      target_host : "www.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/admin.reports.audit.readonly",
        # files.get metadata of files and folders seen in the log
        "https://www.googleapis.com/auth/drive.metadata.readonly"
      ]
      environment_variables : {}
      enable_side_output : false
      example_api_calls : [
        "/admin/reports/v1/activity/users/all/applications/drive?maxResults=10",
        # `{FILE_ID}` is a Drive file id (`doc_id`) from the activity response above, accessible to the impersonated user.
        "/drive/v3/files/{FILE_ID}?supportsAllDrives=true"
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_admin
    },
    "gmail" : {
      source_kind : "gmail",
      availability : "ga",
      enable_by_default : false,
      worklytics_connector_id : "gmail-meta-psoxy",
      display_name : "GMail"
      apis_consumed : [
        "gmail.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "www.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/gmail.metadata"
      ],
      environment_variables : {},
      enable_side_output : false
      example_api_calls : [
        "/gmail/v1/users/me/messages?maxResults=5&labelIds=SENT",
        # YAML `{mailboxId}` is `me` here (the impersonated user). `{MESSAGE_ID}` is a Gmail message id from GET .../messages.
        "/gmail/v1/users/me/messages/{MESSAGE_ID}?format=metadata"
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_user
    },
    "google-chat" : {
      source_kind : "google-chat",
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "google-chat-psoxy",
      display_name : "Google Chat"
      apis_consumed : [
        "admin.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "admin.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/admin.reports.audit.readonly"
      ]
      environment_variables : {}
      example_api_calls : [
        "/admin/reports/v1/activity/users/all/applications/chat?maxResults=10"
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_admin
    },
    "google-meet" : {
      source_kind : "google-meet"
      availability : "ga",
      enable_by_default : false
      worklytics_connector_id : "google-meet-psoxy"
      display_name : "Google Meet"
      apis_consumed : [
        "admin.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "admin.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/admin.reports.audit.readonly"
      ]
      environment_variables : {}
      enable_side_output : false
      example_api_calls : [
        "/admin/reports/v1/activity/users/all/applications/meet?maxResults=10"
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_admin
    },
    "gemini-in-workspace-apps" : {
      source_kind : "gemini-in-workspace-apps"
      availability : "beta",
      enable_by_default : false
      worklytics_connector_id : "gemini-in-workspace-apps-psoxy"
      display_name : "Google Gemini in Workspace Apps"
      apis_consumed : [
        "admin.googleapis.com"
      ]
      source_auth_strategy : local.gws_source_auth_strategy
      target_host : "admin.googleapis.com"
      oauth_scopes_needed : [
        "https://www.googleapis.com/auth/admin.reports.audit.readonly"
      ]
      environment_variables : {}
      example_api_calls : [
        "/admin/reports/v1/activity/users/all/applications/gemini_in_workspace_apps?maxResults=10"
      ]
      example_api_calls_user_to_impersonate : local.google_workspace_example_admin
    }
  }
}
