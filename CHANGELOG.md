# CHANGELOG

Please review [releases](https://github.com/Worklytics/psoxy/releases) for full details of changes
in each release's notes.

Changes to be including in future/planned release notes will be added here.

## [0.7.5]

- Microsoft 365 connectors (`azure-ad`, `outlook-cal`, `outlook-mail`, `msft-teams`, `msft-copilot`, `msft-onedrive`): default rules are now loaded from YAML that matches the rules Worklytics maintains for them, replacing the rules previously defined in Java. No configuration change is needed; the rule variants are selected exactly as before.
  - Endpoints now declare response schemas, so fields Worklytics does not use are dropped rather than passed through.
  - Endpoints are matched by path template, with ids in `no-app-ids` variants required to be pseudonyms (`p~...`).
  - `msft-teams`: `userPrincipalName` on call record identities is now dropped instead of pseudonymized; phone identities' `id` (the phone number) on call records is now pseudonymized in the default variant too.
  - `msft-teams`: chat/channel message `eventDetail` (system events such as calls or members added) keeps only the fields Worklytics uses (event type, ids, call durations/participants, members, initiator); free text such as `chatDisplayName`/`teamDescription` is dropped. In `no-app-ids` variants, `eventDetail.members[].id` is pseudonymized.
  - `no-app-ids` variants: `msft-teams` chat `webUrl` (which embeds both users' ids for 1:1 chats) is dropped, and `msft-copilot` requires a pseudonymized (`p~`) user id in the interactions path.
  - In `no-app-ids` variants, ids embedded in `@odata.nextLink` (and Copilot `sessionId`/`attachmentId`) keep their reversible `p~` form, so paging works as before.
  - Users listings (all MSFT connectors and variants, including `msft-teams`): the `$skiptoken` (or URL-encoded `%24skiptoken`) cursor in `@odata.nextLink`, which embeds the last user's UPN and id, is now tokenized reversibly; the proxy decodes it on the follow-up request, so paging is unchanged.
  - `msft-teams`: phone identities' `id` (the phone number) is pseudonymized on chat/channel messages and chats too (e.g. call participants in `eventDetail`). In `no-app-ids` variants, call record and channel message email addresses, guest and on-premises identity ids and `eventDetail.conversationMemberUser.id` are pseudonymized, and a chat's `lastMessagePreview.from.user.id` comes out as the user's `p~` id.
  - `msft-copilot` (`no-app-ids`): mentions' tag and conversation ids are pseudonymized; sender ids (user, device, non-bot application) are pseudonymized as before.
  - `msft-copilot`: prompt/response and attachment text digests count every AI keyword Worklytics classifies by (eg, "recap"), not only the previous subset.
  - `azure-ad`/Entra ID and the other connectors' group/user lookups: the reserved `delta` segment (`/groups/delta`, `/users/delta`) is no longer treated as an entity id; delta queries aren't allowed.
  - `outlook-cal`: event listings also accept the `calendars('{id}')/events` form Microsoft Graph returns in next-page links, and single events are also allowed under `calendars/{calendarId}/events/{eventId}`. Zoom `pwd=` stripping in event bodies/previews stops at whitespace, so a password at the end of one retained Zoom URL no longer removes the next URL; only URLs whose host is a single label under `zoom.us` are retained, split from any surrounding markup, text or HTML-encoded spaces. The recurring-event `instances` route (unused by Worklytics) is no longer allowed. `outlook-cal`/`outlook-mail`: `mailboxSettings` no longer accepts query parameters (as the previous Java rules; Worklytics sends none).
  - `msft-teams`: the call records listing allows `$skiptoken`, so its next-page links are followed. `outlook-mail`: a single message addressed through its folder (`mailFolders/SentItems/messages/{id}`) is sanitized as a message (the folder listing rule no longer matches it).
  - `msft-teams`: query parameters Worklytics doesn't send are no longer allowed: `$filter` on teams, channels, single call records and attendance reports; `$search` on chat messages, online meetings and attendance reports (`no-app-ids` routes that accept any parameter are unchanged).
  - Query parameters are limited to the ones Worklytics sends plus those Graph puts in next links (e.g. `$search` is no longer allowed):
    - `azure-ad`/`outlook-*` groups listing: `$select`, `$filter`, `$count`, `$top`, `$skiptoken`; a single group: none. Group members: only the collection and its `microsoft.graph.user`/`microsoft.graph.group` casts (no single member or `$ref` lookups), with `$top`, `$select`, `$count`, `$skiptoken` (no longer `$orderBy`).
    - `outlook-cal` events, calendars' events and calendarView: `startDateTime`, `endDateTime`, `$top`, `$skip`, `$skiptoken`, `limit`; a single event: none.
    - `outlook-mail` sent items: `$top`, `$filter`, `$orderBy`, `$skip`, `$skiptoken`; a single message: none.
    - `msft-teams` call records listing: no `$filter`. `msft-copilot` `no-app-ids` interactions: `$filter`, `$top`, `$skiptoken` (as the default variant).
    - `/users` (`azure-ad`, `outlook-*`, `msft-copilot`): `$top`, `$select`, `$filter`, `$skiptoken` (no longer `$orderBy`/`$count`, which Worklytics doesn't send).
  - `outlook-cal`: event bodies and previews keep only Zoom join links (`https://{sub}.zoom.us/j/{meetingId}`), without their query or fragment; host start links (`/s/...?zak=...`) and other Zoom pages are dropped.
  - `msft-teams` PSTN calls: `callId` is tokenized (same values as before), and next links naming the function's parameters `from`/`to` are accepted.
  - `outlook-cal`: Zoom host start links (`/s/...`) and `zak=` host keys are also removed from location fields and meeting URLs (labels and Teams join URLs unchanged); a Zoom join link ending a sentence (`.../j/123.`) is kept in bodies, without the punctuation.
  - `msft-teams` `no-app-ids`: `eventDetail.chatId` and `eventDetail.meetingChatId` in chats' last-message previews, and `eventDetail.meetingChatId` in messages, are pseudonymized reversibly, like the chat id.
  - Docs: the `msft-teams` and `msft-copilot` `_no-userIds.yaml` example rules are renamed `_no-app-ids.yaml`, and `entra-id_no-app-ids_no-orig.yaml` is removed.
- `outlook-cal`: example API call for calendar view now uses `/v1.0/users/{id}/calendar/calendarView`, the path the rules allow (`terraform plan` may show this change in the generated example calls/test scripts).
- Quantum readiness, non-breaking. New installs use an RSA-3072 self-signed external API load balancer key, an RSA-3072 default for webhook signing keys (AWS `RSA_3072`, GCP `RSA_SIGN_PKCS1_3072_SHA256`), and a pseudonym encryption secret with at least 256 bits of entropy (still AES-256 via PBKDF2-HMAC-SHA256). Existing encryption secrets, self-signed keys, and webhook KMS key versions are not replaced (`lifecycle` `ignore_changes`). See [Quantum Readiness](docs/security/quantum-readiness.md). The private CA sketch uses P-384 (`EC_P384_SHA384`). Commands to replace an existing encryption secret, self-signed key, or webhook signing key on purpose are in that page (`terraform apply -replace`; `terraform taint` only when apply runs in CI and cannot take `-replace`). Worklytics expects that the encryption key may be rotated and fails gracefully in that case.
- `psoxy-constants`: new GCP outputs that split feature-specific IAM requirements from the core needed to host Psoxy, so deployments without webhook collectors or async API mode can grant less: `required_gcp_roles_to_provision_host_core` / `required_gcp_perms_to_provision_host_core`, `required_gcp_roles_to_provision_webhook_collectors` / `required_gcp_permissions_to_provision_webhook_collectors` (Pub/Sub, Cloud Scheduler), `required_gcp_roles_to_provision_webhook_auth_keys` / `required_gcp_permissions_to_provision_webhook_auth_keys` (Cloud KMS, only if a collector sets `provision_auth_key`), and `required_gcp_roles_to_use_async_api` / `required_gcp_permissions_to_use_async_api` (Pub/Sub). Existing outputs are unchanged: `required_gcp_roles_to_provision_host` / `required_gcp_perms_to_provision_host` still include Pub/Sub and Cloud Scheduler. If webhook collectors provision their signing keys (`provision_auth_key`) and you grant roles from this module, add `required_gcp_roles_to_provision_webhook_auth_keys` to get Cloud KMS Admin. The module now has Terraform tests that fail if an existing output is removed or the host requirements change.

## [0.7.4]

- `chatgpt-enterprise`: Compliance Logs Platform rules now cover four more event types - `AUDIT_LOG` (Agent Channel Audit, Slack/Microsoft Teams default-agent invocations), `AGENT_TRACES` (OTLP span telemetry), `CODEX_TURN` (per-turn Codex usage/cost/classification), and `CODEX_SECURITY_LOG` (Codex security scan configuration/finding/patch events) - plus `version_id` on Codex Site deployment events (independent of `version_number`) and `!<redact>` on citation URLs (`message.content.annotations[*].urls`), replacing the prior reversible `!<tokenize>`. See [docs/sources/chatgpt-enterprise/README.md](docs/sources/chatgpt-enterprise/README.md) for the updated per-event-type scope table.
- `claude-enterprise-analytics`: fixes `/user_usage_report` and `/user_cost_report` actor email, which the API returns as `email_address` (previously the rules expected `email`, so the real field was dropped). Adds the Usage and Cost Analytics API endpoints `/v1/organizations/analytics/usage` and `/v1/organizations/analytics/cost` (beta; actor `user_id`, `email_address`, `api_key_id`, `service_account_id` and federated `subject` pseudonymized), `chat_cowork_unified_metrics` on `/analytics/users`, and pseudonymized `scoped_api_key_id` on spend limit endpoints.
- `claude` / `claude-code`: allow-list newer API fields - `api_key_name` (pseudonymized) on activity and usage-report actors, `added_as_context`/`thinking_redacted` on message content blocks, `md5`/`size_bytes`/Microsoft Purview sensitivity labels on files, `scheduled_task_id` on sessions, and `is_remote` on Claude Code usage reports.
- `chatgpt-enterprise`: adds Custom GPTs endpoint `/v1/compliance/workspaces/{workspaceId}/gpts` (owner/recipient/version-author ids and `builder_name` pseudonymized, GPT names/descriptions redacted, instructions/conversation starters digested); `AUTH_LOG` and `APP_AUTH_LOG` examples added.
- `cursor`: allow-list `product`, `projectId` and `projectName` on usage events; `projectName` (user-given) is pseudonymized.
- `claude`, `confluence`, `gitlab`, `zoom`: response schemas no longer list `sourceId`, an internal Worklytics field the APIs never return. No change to sanitized output; existing custom rules that mention it are a no-op.
- `glean`: `/insights` allow-lists `person.metadata` (with `email` and `aliasEmails` pseudonymized), `numMcpCalls` and `departmentName`; replaces `person.emailAddress`.
- `gemini-in-workspace-apps`: activity `resourceDetails[].ownerDetails` is now allow-listed, with owner user/group emails pseudonymized (and, in the `_no-app-ids` variant, owner ids too); the previous broad `resourceDetails[*]..email` pseudonymization is replaced by these explicit paths.
- `github`: GraphQL member and SAML-linked user `id` and `databaseId` are now pseudonymized (previously `id` passed through as-is and `databaseId` was dropped). `databaseId` pseudonyms match the REST `/orgs/{org}/members` `id` pseudonyms, so the two can be joined.
- `gong-metrics`: allow-list `managerId` (pseudonymized) on `/v2/users`.
- Rules for API connectors loaded from YAML now match the rules Worklytics maintains for them. Changes beyond the entries above:
  - `claude-enterprise-analytics`: no longer allows the `user_ids[]`, `claude_tag_user_ids[]`, `rbac_group_ids[]` and `actor_ids[]` filter params. Worklytics never sends them, and allowing them let a caller filter by a known raw id to learn whether matching rows exist.
  - `chatgpt-enterprise`: legacy `/conversations` and `/conversations/{conversationId}/messages` endpoints are no longer allowed (OpenAI removed them; Worklytics uses `/logs`). Organization-scoped `/logs/{logFileId}` now pseudonymizes every `email` and `user_id`, not only those under `payload.identity`.
  - `atlassian-organization`: `actionCategory` is no longer allow-listed on audit events.
  - `gmail`: message endpoints now have response schemas, so fields Worklytics does not use are dropped; `/messages/{messageId}` allows only the `format` query param.
  - `slack-discovery-api`: `is_moved` is typed `boolean`; the integer values the API returns now come through as `null`.
  - Other connectors: formatting only (for example, `encoding: "URL_SAFE_TOKEN"` is no longer written out, as it is the default).
- `gcp`: Terraform sets `build_config.automatic_update_policy` on Cloud Functions gen2 (API, bulk, and webhook connectors) so Google's runtime/base-image security patches roll out without redeploying the proxy bundle. We recommend keeping this enabled. GCP's effective default can depend on how a function was first deployed; some customers may see an in-place Terraform change on the next apply when this module setting is applied.
- Client-assertion algorithm: `CLIENT_ASSERTION_ALGORITHM`, when set, selects the OAuth client-assertion `alg` (`RS256`, `RS384`, `RS512`, `PS384`, `ES256`, `ES384`, or `ES512`). When unset, a P-256, P-384, or P-521 private key selects `ES256`, `ES384`, or `ES512`; an RSA key stays `RS256` because the PEM does not name a hash. The deprecated `azuread-local-cert` scripts generate RSA-3072. Microsoft Entra application certificates accept only RSA, so that path uses `PS384` or `RS384` and not an EC algorithm. RSA and ECDSA are not quantum-resistant at any size. An instance logs once for a smaller classical choice (RSA below 3072 bits, a curve other than P-384, or `RS256`). RSA-3072, P-384, `PS384`, `RS384`, and `ES384` are larger classical signatures, not quantum-resistant ones. ML-DSA is a post-quantum signature these peers do not accept today. GitHub App auth does not warn: RS256 is the only algorithm GitHub accepts, and GitHub generates the key, so there is no stronger alternative today. IAM `signJwt` does not warn; Google chooses that managed key and the API does not take an algorithm. `client_secret` and Microsoft federated credentials are unchanged.
- bulk (`RecordRules`): optional `PARALLEL_PROCESSING_THREADS` (positive integer, max `128`) for ordered parallel sanitization within a single file; Terraform bulk connectors accept `parallel_processing_threads` and set `BULK_PROCESSING_TIMEOUT_SECONDS` from the connector execution timeout (deprecated env aliases `PARALLEL_RECORD_PROCESSING_THREADS` / `PARALLEL_RECORD_PROCESSING=true`). Logs a warning when set but matched rules are not `RecordRules`. Parallel workers share one genMetadata token scope for object metadata.

## [0.7.3](https://github.com/Worklytics/psoxy/releases/tag/v0.7.3)
- `chatgpt-enterprise-analytics` new connector in **beta**; imports per-user daily ChatGPT and Codex usage (chats, messages, credits/cost, token counts, per-client/per-model breakdowns, Codex code attribution) from OpenAI's ChatGPT Enterprise Analytics API; see [docs/sources/chatgpt-enterprise-analytics/README.md](docs/sources/chatgpt-enterprise-analytics/README.md)
- `codex-enterprise-analytics` marked **deprecated**: OpenAI is deprecating the Codex-only endpoint this connector uses, in favor of the combined endpoint above. Existing connections are unaffected; new connections should use `chatgpt-enterprise-analytics` instead.
- `!<tokenize>`: optional `includeEncrypted` (default `false` when omitted). Set `includeEncrypted: true` for reversible `p~` tokens; `false` for hash-only `t~`. Deprecated `includeReversible` is honored the same way. Shipped connector rules now set `includeEncrypted: true` where reversible tokens are required.
- Pseudonymize transforms: shipped rules migrated from `includeReversible` to `includeEncrypted`; `includeReversible` remains deprecated but accepted. Either flag set to `true` produces reversible `p~` tokens where applicable.
- `aws` bulk connectors: optional `file_prefix` / `file_suffix` (native S3 notification filters) or `file_pattern` (EventBridge wildcard rule on object keys) in Terraform (`bulk_connectors`, `custom_bulk_connectors`, and `custom_bulk_connector_arguments`) to limit which input-bucket uploads invoke the bulk Lambda; `file_pattern` is mutually exclusive with prefix/suffix. EventBridge rule names use the same `{env_id}-{connector_id}` prefix as the bulk Lambda. Provisioner policy adds EventBridge rule/target permissions. See [Bulk input triggers (S3)](docs/aws/bulk-s3-triggers.md).
- Bulk storage handlers (AWS S3 and GCP GCS): clearer logs (`Triggered for object …`, `Processing object …`, `skipped … - no applicable rules`); skip files with no matching path rules without throwing or opening streams; AWS bulk Lambda accepts EventBridge S3 Object Created events in addition to direct S3 notifications.
- **Breaking (`aws` webhook collectors):** `collection_enabled` defaults to `false`. The first apply deploys the collector and `/.well-known/*` without a JWT authorizer, and the Lambda refuses to store webhook payloads. Set `collection_enabled = true` and apply again to create the authorizer and accept `POST /collect`. Existing AWS webhook collectors stop collecting until that second apply. GCP collectors are unchanged (`COLLECTION_ENABLED=true`).

## [0.7.2](https://github.com/Worklytics/psoxy/releases/tag/v0.7.2)
- `aws`: example leaves VPC off by default. `vpc.tf` and the `vpc_config` block in `main.tf` are commented out, so Lambdas use function URLs and API Gateway stays off (`use_api_gateway_v2` defaults to `false`). Uncomment both to attach Lambdas to a VPC, which forces API Gateway v2.
- health check: `version` now reports `javaSourceCodeVersion` when available, falling back to the bundle filename; filename parsing also handles prebuilt `.zip` bundles (eg, `psoxy-gcp-0.7.0.zip` -> `0.7.0`), which were previously returned unparsed.
- `textDigest` (transform and augment) `keywords`: keywords made of several words (`pull request`, `code review`) or containing punctuation (`dall-e`, `e-mail`) now match. Previously the proxy compared one word at a time, so these never matched. Matching stays case-insensitive and whole-word. This affects `claude`, `chatgpt-enterprise` and `glean-customer-events-log-bulk`: the `keywords` counts in their sanitized output now include these phrases. Single-word keywords are unchanged, except that letters with accents now count as part of a word (`code` no longer matches `Codeänderung`).
- `atlassian`: added two new connectors, `jira-cloud-service-account` and `confluence-cloud-service-account`, authenticating via [Atlassian OAuth 2.0 credentials for service accounts](https://support.atlassian.com/user-management/docs/create-oauth-2-0-credential-for-service-accounts/) (`client_credentials` grant, reusing the existing `ClientCredentialsGrantTokenRequestBuilder`/`CREDENTIALS_FLOW=client_secret` path already used by `salesforce` - no Java code changes). Unlike the existing `jira-cloud`/`confluence-cloud` connectors' user-delegated OAuth 2.0 (3LO) `refresh_token` flow - which requires re-running an interactive browser-consent flow at least annually, since Atlassian caps a 3LO "token family" at a 1-year max lifetime - the service-account credential has no refresh token and no stated expiration on the `CLIENT_SECRET` itself. New connections should use the `-service-account` variants; see [Jira Cloud](docs/sources/atlassian/jira/README.md) and [Confluence Cloud](docs/sources/atlassian/confluence/README.md) (each covers both the recommended service-account setup and the deprecated 3LO one, at the bottom). The new connectors share `worklytics_connector_id`/rules/example calls with their non-`-service-account` counterparts, so they deep-link to the same Worklytics-side connector definitions.
  - **`jira-cloud` and `confluence-cloud` are now marked `deprecated`** (still fully supported, not removed) in favor of the `-service-account` variants above, to avoid forcing a breaking migration onto existing deployments. Per plan discussed on #1488, a future major version will swap the auth scheme of `jira-cloud`/`confluence-cloud` themselves to service-account credentials (returning them to `ga`/`beta`) and deprecate the `-service-account` variants in turn.

## [0.7.1](https://github.com/Worklytics/psoxy/releases/tag/v0.7.1)
- `aws`: VPC example `vpc.tf` improved, public/private segmentation and security groups.
- `chatgpt-enterprise`: improved documentation re setup instructions.
- TODO markdown and test scripts: disabled underneath as local files, but still present; legacy examples should continue to created; fresh copies of examples will create a top-level, from `todos.tf`.
- Pseudonymize transforms: `includeReversible` is deprecated in favor of `includeEncrypted` (same behavior: return an encrypted form of the pseudonym alongside the hash). Existing rules that set `includeReversible` continue to work, including an explicit `false`. Setting both flags logs a warning and `includeEncrypted` takes precedence.
- Google Workspace connectors: optional `api_client_auth_method = "workload_identity_federation"` (IAM `signJwt`, no downloaded SA keys). Opt in via `google_workspace_connector_settings` on the Google Workspace connectors module in `main.tf`. New example clones (`./init` / `init-tfvars.sh`) write that setting when Google Workspace sources are enabled; existing `terraform.tfvars` and the module default remain `service_account_key`. `psoxy-constants` now splits provisioner roles/permissions: Key Admin is only for the default `service_account_key` path; Workload Identity Pool Admin is only for AWS WIF. See [Google Workspace](docs/sources/google-workspace/README.md).
- AWS GWS WIF: prefix the workload identity pool provider id and display names with `environment_id` (project-global IDs; `psoxy-` fallback when environment id is empty).
- `gcp`: bucket-writer custom role adds `storage.objects.update` so streamed GCS writes can PATCH object metadata (genMetadata token totals). A 403 on that PATCH is ignored (BYO IAM / older role). Still narrower than `roles/storage.objectUser` (no get/list/restore).
- Webhook collectors: `enable_gen_metadata` grants the same Bedrock/Vertex IAM as API and bulk connectors, so `!<classify>` / `!<genMetadata>` in webhook rules can reach the cloud backend.
- Bulk CSV/Parquet: augment columns derived from rules are written on every row; a failed or unmatched augment is an empty cell so the first row cannot drop the column for the rest of the file.
- `classify`: match an exact class (or JSON string) first, then a whole-token fallback, so labels cannot match inside unrelated words (`A` in `Answer`).
- `gcp`: Vertex IAM `for_each` is keyed by connector id; service-account emails are values so `terraform plan` works when those emails are unknown.
- `claude-enterprise-analytics`: `/user_usage_report` and `/user_cost_report` now allow-list `bucket_width` (so a single request can return one row per day, via `bucket_width=1d`, instead of one row aggregating the whole requested range) plus the Claude Tag / RBAC-group / Slack-channel query params (`claude_tag_categories[]`, `claude_tag_user_ids[]`, `rbac_group_ids[]`, `slack_channel_ids[]`, `exclude_deleted_users`) and response fields (`claude_tag_category`, `claude_tag_user_id`, `rbac_group_id`, `slack_channel_id`, `starting_at`, `ending_at`) that were already present in Anthropic's API but not yet allow-listed. `claude_tag_user_id` is pseudonymized like other user identifiers on this connector.
- `salesforce`:
  - forward `Sforce-Limit-Info` and `Sforce-Query-Options` request headers to Salesforce on Task/Event/composite/query endpoints. Lets connections set a smaller `batchSize` via `Sforce-Query-Options` to mitigate `SocketTimeoutException`s on large query responses; previously these headers were silently dropped.
  - `salesforce`: removed the `/composite` (Task+Event batch) endpoint. It wasn't in use; Task and Event are already fetched via separate `queryAll` endpoints, and the combined-batch response made error handling for partial failures unreliable. The unrelated `/composite/sobjects/Account` (bulk-by-ID account lookup) endpoint is unaffected.
- `github`, `github-copilot`, and `github-enterprise-server`: pseudonymize `external_identity_nameid` and `external_identity_username` on organization audit-log events, which seems to appear on some audit log entries.
- `aws`: new deployments name the caller IAM role `*SanitizedDataAccessor` instead of `*Caller`. Existing deployments retain the legacy role name via lifecycle `ignore_changes` until 1.0.


## [0.7.0](https://github.com/Worklytics/psoxy/releases/tag/v0.7.0)
- Release cut/QA/publish orchestration (`prep.sh`, `rc-to-main.sh`, local `publish.sh`, example-repo PR helpers) moved to the internal `Worklytics/proxy-dev` repo. GitHub Actions in this repo still publish Maven packages and deployment bundles.
- **Breaking (`gdrive`):** required OAuth scope changes from `drive.metadata.readonly` to `drive.readonly`. Google's Drive API `revisions.list` returns incomplete (often empty) revision histories for Docs/Sheets/Slides under metadata-only scopes; Google has confirmed this is intended, permanent behavior and recommends `drive.readonly` for complete histories. Existing deployments must update both the proxy `OAUTH_SCOPES` (Terraform apply from this release does this) **and** the Domain-wide Delegation grant in the Google Workspace Admin console. See [gdrive README](docs/sources/google-workspace/gdrive/README.md).
- `claude`: add support for the Compliance API's local and remote sessions endpoints (`GET /v1/compliance/apps/sessions/local`, `GET /v1/compliance/apps/sessions/remote`, and their `.../messages` endpoints), covering Claude Code and Cowork (local and remote) session/message data alongside existing chat/activity coverage. See [docs/sources/anthropic/claude/README.md](docs/sources/anthropic/claude/README.md).

## [0.6.9](https://github.com/Worklytics/psoxy/releases/tag/v0.6.9)

- `aws`: least-privileged provisioner policy (`psoxy-constants` `aws_least_privileged_policy`) adds tagging permissions needed when provider `default_tags` is set — notably `logs:ListTagsForResource` / `logs:TagResource` / `logs:UntagResource` (current CloudWatch Logs tagging APIs), `s3:PutObjectTagging` (proxy JAR upload when building from source), `lambda:ListTags` / `lambda:TagResource` / `lambda:UntagResource`, and IAM `ListRoleTags` / `ListPolicyTags`. Docs call out the requirement.
- `gcp`: **beta** first-class optional external Application Load Balancer (ALB) via `external_api_alb` on `gcp-host` (replaces the prior root `external-api-alb.tf` composition). Cloud Armor IP rules apply only when `allowed_data_access_ip_blocks` is non-null. BYO ALB remains available via `api_connector_external_lb_host`. If you applied the old root composition, destroy those root ALB resources (or `terraform state mv` into the new module addresses) before upgrading. Enabling the ALB may add `hashicorp/tls` to your root provider lockfile (self-signed PoC path).
- `msft-onedrive`: adding support for a new **beta** connector for fetching Microsoft OneDrive data from users and groups via Microsoft Graph API. See [docs/sources/microsoft-365/msft-onedrive/README.md](docs/sources/microsoft-365/msft-onedrive/README.md) for details.
- `gcp`: add troubleshooting guidance for common deploy failures (permission prerequisites, org-policy networking constraints).
- `allowedQueryParams` rule checks are now case-insensitive (e.g., `$top` and `$TOP` are treated as equivalent).
- `codex-enterprise-analytics` new connector in **beta**; imports per-user daily Codex usage (threads, turns, credits, token counts, per-client/per-model breakdowns, code attribution) from OpenAI's Codex Enterprise Analytics API; see [docs/sources/codex-enterprise-analytics/README.md](docs/sources/codex-enterprise-analytics/README.md)
- Dependencies: update Java libraries within current majors (notably Dagger 2.60, AWS SDK 2.52, Google Cloud libraries BOM 26.86, JUnit 5.14, OpenNLP 2.5.11, BouncyCastle 1.85, google-http-client 1.47) and Maven plugins; update npm tooling deps / security overrides for `psoxy-test`, `schema-tool`, and `js-reference` (brace-expansion 5.0.9, ip-address 10.5.0, js-yaml 4.3.1).
- `claude-enterprise-analytics`: add support for Claude Spend Limits API endpoints. Existing connections must recreate the API key with the new `read:spend_limits` scope (scopes are fixed at key creation and cannot be changed later).
- `slack-analytics`: set `FOLLOW_REDIRECTS=FALSE` so async 3xx Location URLs are intercepted by the proxy rather than followed by the HTTP client (terraform plan may show that env var change).

## [0.6.8](https://github.com/Worklytics/psoxy/releases/tag/v0.6.8)
- `gcp`: optional external Application Load Balancer in front of API connector deployments via root `external-api-alb.tf` composition (superseded in 0.6.9 by first-class `external_api_alb` on `gcp-host`).
- `zoom`: default rules updated.
- Anthropic connectors (`claude`, `claude-enterprise-analytics`): rules updated.
- Google Workspace connector docs: document GCP APIs and DWD scope strings.
- example-repo publish scripts: keep LF line endings for WSL shebang compatibility.

## [0.6.7](https://github.com/Worklytics/psoxy/releases/tag/v0.6.7)
- bulk: support JSONL input format.
- `claude-code` / `sales-for-copilot`: **beta** bulk connector support for AI tool usage data.
- `gcp`: skip Google Workspace provisioning when not configured.
- `aws`/`gcp`: fix Terraform plan failure when `enable_remote_resources = true` but no artifacts bucket exists (e.g. with a prebuilt `deployment_bundle`). When remote resources are enabled, an artifacts bucket is now provisioned if one is not already created or provided via `artifacts_bucket_name` / `custom_artifacts_bucket_name`.
- `msft-onedrive`: adding support for a new connector for fetching Microsoft OneDrive data from users and groups via Microsoft Graph API. See [docs](docs/sources/microsoft-365/msft-onedrive/README.md) for details.
- `zoom`: meeting-related endpoints that take a meeting UUID (`/v2/meetings/...`, `/v2/past_meetings/...`, `/v2/report/meetings/.../participants`) now use `pathRegex` instead of `pathTemplate`, so requests with a single unencoded `/` in the meeting ID are allowed, while encoded `/` (`%2F`) and `//` (`%2F%2F`) continue to work. Path templates cannot match an unencoded embedded `/`. **Anyone who has customized Zoom rules should apply the same `pathRegex` change** (see [`docs/sources/zoom/zoom.yaml`](docs/sources/zoom/zoom.yaml)).
- fix duplicate query parameters from API Gateway 1.0 payloads.
- fix possible null body in side outputs.
- `gcp`: bulk connector memory controls.
- secret reads: handle transient failures when fetching secrets.

## [0.6.6](https://github.com/Worklytics/psoxy/releases/tag/v0.6.6)
- `gcp`: reduce apparent Terraform drift on repeat applies.
- `gcp`: VPC troubleshooting documentation and related Terraform style fixes.
- `chatgpt-enterprise`: fix logs sanitization regression from rules update.


## [0.6.5](https://github.com/Worklytics/psoxy/releases/tag/v0.6.5)
- added `claude-enterprise-analytics` connector in **beta**; imports per-user daily activity, token usage, and cost data from the [Claude Enterprise Analytics API](https://support.claude.com/en/articles/13703965-claude-enterprise-analytics-api-reference-guide); see [docs/sources/anthropic/claude-enterprise-analytics/README.md](docs/sources/anthropic/claude-enterprise-analytics/README.md)

## [0.6.4](https://github.com/Worklytics/psoxy/releases/tag/v0.6.4)
- `aws`: consolidate IAM policies at the `aws-host` level to reduce per-connector policy/attachment churn (important for customers with low per-role IAM policy limits). PsoxyCaller now receives a single `CallerAccess` policy (lambda invoke, when applicable, plus read access to all provisioned output buckets: bulk sanitized, async, side-output, webhook, and lookup). Non-caller lookup-table accessor roles receive per-lookup `LookupBucketRead` policies scoped to their lookup bucket only. Bulk connector testing uses S3 bucket policies on each input/sanitized bucket granting the Terraform test principal upload/read/delete as needed, avoiding additional IAM policy attachments on the test role. **Upgrading customers should expect Terraform to destroy and recreate several IAM policies and attachments**; effective access should be unchanged, but we encourage reviewing the plan.

## [0.6.3](https://github.com/Worklytics/psoxy/releases/tag/v0.6.3)
- `aws`: add `test_aws_principal_arns` for testing (defaults to Terraform runner when `provision_testing_infra` is true); grants assume-Caller access and bulk input-bucket upload via S3 bucket policy, separate from production `caller_aws_arns`.
- `gcp`: fix Terraform compatibility when upgrading to v0.6.x with an older `hashicorp/google` provider lock file; require provider `>= 7.0` in modules and use `detect_md5hash` for deployment bundle change detection.
- `slack-analytics`: added `admin.analytics.messages.metadata` and `admin.analytics.messages.activity` endpoints; improved connector documentation.

## [0.6.2](https://github.com/Worklytics/psoxy/releases/tag/v0.6.2)
- `chatgpt-enterprise`: update rules to align to new api, support async

## [0.6.1](https://github.com/Worklytics/psoxy/releases/tag/v0.6.1)
- `aws`: add explicit `filter {}` to S3 bucket lifecycle rules for compatibility with `hashicorp/aws` provider 6.x.
- `aws`: require `hashicorp/aws` provider `>= 6.0` in AWS host and component modules (was `>= 5.0` or unconstrained).
- `gcp`: custom rules previously stored as secrets will now be configured as environment variables on the Cloud Run function, as gen 2 supports sufficiently large environment variables to accommodate this.
- `gcp`: grant `proxy-builder-sa` the additional Cloud Build IAM roles required for Gen2 function builds (read access to `gcf-v2-sources-*` staging buckets, Cloud Logging, Artifact Registry).
- `textDigest` rule now accepts an optional list of `keywords` to tally the occurrence of specific keywords in the text.
- performance: optimized `redactExceptPhrases` rule to use non-reluctant matchers.
- support fetching redirect locations in async mode for APIs that use 3xx responses to indicate async processing (e.g., Slack Analytics).
- **beta** Remote Resources: added infrastructure support for loading rules, NLP models, and LLM
  weights from a remote cloud storage bucket (S3/GCS). Gated behind `enable_remote_resources`
  variable on `aws-host`/`gcp-host` modules, which defaults to `false`. **Existing users upgrading
  will see NO changes in `terraform plan`**; the new variable must be explicitly set to `true` to
  opt in. IAM grants follow PoLP — scoped to specific object path prefixes, not the full bucket.
  Default will change to `true` in 0.7.x. See [docs/configuration/remote-resources.md](docs/configuration/remote-resources.md).
  - `aws`: when enabled, each Lambda receives `s3:GetObject` scoped to instance-specific and shared
    path prefixes within the artifacts bucket.
  - `gcp`: when enabled, each Cloud Function's service account receives `roles/storage.objectViewer`
    with IAM Conditions scoping access to instance-specific and shared path prefixes.
- `Gong Bulk`: adding documentation about supporting Gong Bulk data imports through Psoxy.

## [0.6.0](https://github.com/Worklytics/psoxy/releases/tag/v0.6.0)

**BREAKING / UPGRADE NOTES:**
- `aws`: Minimum `hashicorp/aws` provider version is now `~> 6.0`. When upgrading, users must update the version constraint under `terraform { required_providers { ... } }` for `hashicorp/aws` to this version or later, and run `terraform init -upgrade` to apply.
- `gcp`:
  - Minimum `hashicorp/google` provider version is now `~> 7.0`. When upgrading, users must update the version constraint under `terraform { required_providers { ... } }` for `hashicorp/google` to this version or later, and run `terraform init -upgrade` to apply. Our GCP example sets `version = "~> 7.0"` in root `main.tf`.
  - `default_labels` is no longer passed into Psoxy modules. Set it on the root `provider "google"` block instead (see `infra/examples-dev/gcp/main.tf`). Provider 7.x applies `default_labels` to supported resources automatically; remove any `default_labels` arguments from module calls when upgrading from 0.5.x.
  - Terraform provisions a Docker repository in Artifact Registry for Cloud Functions Gen 2. Your deployer needs **Artifact Registry Editor** (`roles/artifactregistry.editor`) — the least-privileged predefined role that includes `artifactregistry.repositories.create`. (`roles/artifactregistry.repoAdmin` manages artifacts in existing repositories but cannot create them; `roles/artifactregistry.admin` also works but grants additional permissions such as `repositories.setIamPolicy`.) Custom roles built from `required_gcp_perms_to_provision_host` need `create`, `update`, `get`, and `list`; `repositories.delete` is only required for `terraform destroy` and is included in `required_gcp_permissions_to_host` instead. See [docs/gcp/getting-started.md](docs/gcp/getting-started.md).
- `azuread`: Recommended upgrade of target `hashicorp/azuread` provider to `~> 3.0` (or later). When upgrading, users are recommended to update the version constraint under `terraform { required_providers { ... } }` for `hashicorp/azuread` and run `terraform init -upgrade` to apply.
- DEPRECATION: Top-level connector specific Terraform variables (e.g., `salesforce_domain`, `gong_instance_subdomain`, `github_enterprise_server_host`) have been deprecated. These should now be passed through the new `connector_settings` map variable.

**OTHER CHANGES:**
- `aws`/`gcp`: Upgraded deployment runtime environments to Java 25, while maintaining Java 21 byte-code and language-level compatibility.
- `gcp`: Dedicated `proxy_builder_sa` service account is now provisioned and used for Cloud Build operations when provisioning Cloud Functions, eliminating project-level IAM dependencies on the default Compute Engine service account.
- `gcp`: When upgrading from 0.5.x, you will see the `google_service_account_iam_member.act_as` IAM binding destroyed and a new `google_service_account_iam_member.tf_runner_act_as` created for each connector. This is an automatic, no-op rename handled by a `removed` block — no manual `terraform state rm` is required.
- `zoom`: Default rules for Zoom have been updated, removing fields and endpoints not required.
- `pseudonymizeRegexMatches`: apply the pseudonymization to any match found in the field instead of the first one.
- Atlassian Organization API: added new connector for fetching audit events from Atlassian Organization API, which provides access to audit events from users and tools like Rovo.
- GitLab: added support for GitLab (gitlab.com) and Self-Managed/Dedicated instances
- Gong Metrics: fixed how endpoint and auth is used. Rules updated with pagination fixes.

## [0.5.18](https://github.com/Worklytics/psoxy/releases/tag/v0.5.18)
- `aws`: updated IAM policy for invoking lambda functions, to reflect AWS perm changes; anyone deploying NEW api connectors on AWS will have to use this version or later, or backport similar change. (See https://docs.aws.amazon.com/lambda/latest/dg/urls-auth.html)
- `Glean`: Added new connector for supporting fetching user insights and entity listings from Glean's REST API.
- `Gong Metrics`: Added new connector for supporting fetching Gong user stats data from Gong's REST API.
- `Salesforce`: Support `queryAll` endpoint for fetching archived records. Support reversible user IDs when fetching users.

## [0.5.16](https://github.com/Worklytics/psoxy/releases/tag/v0.5.16)
- `Claude Code`: support basic rules for Claude Code

## [0.5.14](https://github.com/Worklytics/psoxy/releases/tag/v0.5.14)
- `gcp`: Cloud function deployment now requires [Compute Viewer](https://docs.cloud.google.com/iam/docs/roles-permissions/compute#compute.viewer) role to read Compute Engine metadata for the project. See [docs/gcp/getting-started.md](docs/gcp/getting-started.md) for details.
- `gcp`: Cloud function deployment now requires [Cloud Run Admin](https://docs.cloud.google.com/iam/docs/roles-permissions/run#run.admin) role instead of Cloud Run Developer. See [docs/gcp/getting-started.md](docs/gcp/getting-started.md) for details.

## [0.5.11](https://github.com/Worklytics/psoxy/releases/tag/v0.5.11)
- `Salesforce`: adding support for fetching Task and Events and dropped support for ActivityHistories. No need to use `viewAllData` administrative permission anymore.
- `aws`: may see some churn in TODO 2 files, due to changing parameters in test tool
- `outlook-mail`/`gmail` - email handling fixed to deal with non-ASCII chars in names without breaking

## [0.5.10](https://github.com/Worklytics/psoxy/releases/tag/v0.5.10)
- `GitHub`: adding support for returning `RateLimit` information for GraphQL.
- `gcp`: `timeout_seconds` configurable for bulk connectors.
- `Jira Cloud`: removed `read:accounts` permission from documentation.


## [0.5.9](https://github.com/Worklytics/psoxy/releases/tag/v0.5.9)
- `Confluence`: support extensions and previous version from Content Search
- 'gcp' : for customers who were already on v0.5.x, you'll see identity of eventarc triggers for your bulk connectors change from the Compute Engine default SA --> to the SA of the function itself; and an associated IAM role grant so that your SA can recieve eventarc events; this avoids making assumptions about the default permissions you might have on the Compute Engine service account.

## [0.5.8](https://github.com/Worklytics/psoxy/releases/tag/v0.5.8)
- **GCP**: Changed default value of `bucket_force_destroy` from `true` to `false` across all GCP modules. Customers upgrading may see this change from `true` → `false`. To maintain the previous behavior, add `bucket_force_destroy = true` to your terraform.tfvars file.

## [0.5.7](https://github.com/Worklytics/psoxy/releases/tag/v0.5.7)
  - `Confluence`: added new connector for supporting fetching Confluence Cloud data, through OAuth 2.0 (3LO)

## [0.5.4](https://github.com/Worklytics/psoxy/releases/tag/v0.5.4)
  - `Slack Analytics`: added new connector for supporting fetching Slack Analytics data, through `api/admin.analytics.getFile` endpoint
  - Side Outputs: added support; see [docs/configuration/side-outputs.md](docs/configuration/side-outputs.md) for details
  - Supported async responses; see [docs/configuration/async-responses.md](docs/configuration/async-api-data.md) for details
  - added `windsurf` connector in **alpha**; see [docs/sources/windsurf/README.md](docs/connectors/windsurf/README.md)
  - added `cursor` connector in **alpha**; see [docs/sources/cursor/README.md](docs/connectors/cursor/README.md)

## [0.5.3](https://github.com/Worklytics/psoxy/releases/tag/v0.5.3)
  - `aws` - removed `ssm:GetParameterVersion` perm from policies; not a thing
  - support for Side Outputs in `gcp` and `aws` modules; see [docs/configuration/side-outputs.md](docs/configuration/side-outputs.md) for details
  - `GitHub`: allowing `before` and `after` query parameters while fetching issues through *org/repo/issues* endpoint
  - `Jira`: Adding support for `search/jql` endpoint to fetch issues using JQL queries.
  - `Zoom`:
    - support for fetching user settings through `/v2/users/{userId}/settings` endpoint
    - support for fetching cloud recordings through `/v2/users/{userId}/recordings` endpoint

## [0.5.2](https://github.com/Worklytics/psoxy/releases/tag/v0.5.2)
- `slack` : discovery rules now allow names of accounts with `is_bot==true` and with user id as `USLACKBOT` to pass through; are now "default deny" on API fields, returning only data matching expected fields.
- `GitHub Copilot`: Added new connector for supporting fetching Copilot data from GitHub.
- `GitHub`: Rules updated for tokenizing team slug name and redacting URLS not required.
- `Google Gemini for Workspace`: Added new connector for supporting fetching Gemini usage data within a Google Workspace organization.
- `Microsoft 365 Copilot`: Adding support for fetching Copilot interactions through `/beta/copilot/users/{id}/interactionHistory/getAllEnterpriseInteractions` endpoint
- `Zoom`:
  - support for fetching meeting summaries, which opens new `/v2/meetings/{meetingId}/meeting_summary` endpoint in proxy rules
  - support for getting settings from meeting details on `/v2/meetings/{meetingId}`


## [0.5.1](https://github.com/Worklytics/psoxy/releases/tag/v0.5.1)
- `GitHub`: Added rules for fetching commits through repository and pulls using GraphQL
- `gdirectory` connector: a few redundant oauth scopes removed; no impact on functionality. you can remove these from your DWD grants if you wish, but it's not necessary


## [0.5.0](https://github.com/Worklytics/psoxy/releases/tag/v0.5.0)

BREAKING:
  - minimum `azuread` provider version is generally 2.44; if you're using an older version, you'll need to
    upgrade (`terraform init --upgrade`); a state refresh (`terraform refresh`) may help if it complains about unknown attributes
    present in your state
   - `azuread-local-cert` module variables have changed; you must now pass `application_id` instead
    of `application_object_id`; these refer to different values you can obtain via the [Microsoft Entra admin center](https://entra.microsoft.com/#home)
    portal (formally Azure AD portal blade)
  - variables to `aws-host`/`gcp-host` modules to have changed slightly; if you initially copied an
    example based on 0.4.x, you may have to update some variable names in your `main.tf`.
  - minimum `google` provider version is now 5.0; this applies whether you're using GCP-hosted proxy, or merely Google Workspace as a
    data source
  - various migrations applicable to 0.4.x have been removed; if upgrading from 0.4.x, make sure you first upgrade to latest version of 0.4.x (eg, 0.4.61), run
    `terraform apply`, and THEN update to 0.5.x
  - the v0.3 pseudonymization algorithm is no longer supported; attempting to do so should result in an error
  - `scope` field will no longer be sent with JSON-encoded pseudonyms.
  - minimum java version in now 17; java 11 no longer supported (as it's a deprecated runtime in GCP; and Oracle support has ended)

## [0.4.61](https://github.com/Worklytics/psoxy/releases/tag/v0.4.61)
 - added some `columnsToPseudonymizeIfPresent` to survey bulk connectors; these are to avoid PII
   being sent to Worklytics if these unexpected columns sent, but without errors in usual case, when
   these are omitted.

## [0.4.60](https://github.com/Worklytics/psoxy/releases/tag/v0.4.60)
 - Calendar rules change to allow OOO-related snippets to be passed through event title fields;
    this is required for proper OOO-analysis in Worklytics Calendar 3.0 methodology.
 - MSFT Teams: Support for listing callRecords

## [0.4.58](https://github.com/Worklytics/psoxy/releases/tag/v0.4.58)
 - Rules for Outlook Calendar, Outlook Mail and Teams have been updated for *no app id* and *no group id* cases
   to avoid supporting requests with plain user GUIDs instead of pseudonymized.
 - Slack: Including rules for Slack Huddles through *Rooms* as part of conversation history endpoint
 - GitHub: Adding support for [email](https://docs.github.com/en/enterprise-cloud@latest/admin/managing-iam/iam-configuration-reference/saml-configuration-reference#saml-attributes) attribute in SAML response model on GraphQL
 - AWS: you'll see `moved` resources on next apply, relating to refactoring; as well as updating IAM policy that had a wildcard to instead be an explicit list of function ARNs. If you're upgrading from before v0.4.46, you'll see create + destroy instead of move.
 - AWS: if using `MinProvisioner` role from `psoxy-constants` module, we've added a req'd perm to
   that role (to allow tagging lambda functions); without this, `default_tags` option does not work.
 - AWS: bulk-mode ephemeral storage set to 10240 (10GB), raised from free amount of 512MB; this will
   incur small cost. It's billable at $0.0000000309 per GB-second. For most bulk use-cases, files
   are processed in fewer than 30 seconds, and customers process fewer than 10 files per week. So
   expected cost of this is $0.0000927 - less than one-thousandth of a cent.

## [0.4.57](https://github.com/Worklytics/psoxy/releases/tag/v0.4.57)
Several changes in this version will result in visible changes during `terraform plan`/`apply`:
- Permission changes on Microsoft 365:
  - `MailboxSettings.Read` permission has been added for directory connectors (`azure-ad`, `entra-id`)
    This will have NO impact until your Admin grants this permission in the Microsoft 365 Admin
    Center; until that happens, Worklytics will continue to NOT retrieve mailbox settings.
  - `OnlineMeetings.Read.All` and `OnlineMeetingArtifact.Read.All` permissions have been removed from `outlook-cal` connector
- `java17` runtime by default (previously, was `java11`); `java11` is still supported by AWS, but
   will be deprecated by GCP in Sept 2024. As of 0.4, proxy code is still compiled for java 11 - so
   if you wish to keep using `java11` runtime, it will work; if you require this, let us know asnd
   we'll expose option to select runtime version in the Terraform module.

## [0.4.56](https://github.com/Worklytics/psoxy/releases/tag/v0.4.56)
 - due to refactoring, users of Microsoft connectors may see some moves of resources in Terraform
   plan; these will be no-ops.

## [0.4.55](https://github.com/Worklytics/psoxy/releases/tag/v0.4.55)
- For Microsoft Connectors:
  - reference to `msgraph` service principal has been replaced with `data` instead of `terraform` resource.
    For that reason you will see changes in plan related to these resource, but those changes are only related on the resources for Terraform
    state as the kind (*data* from *resource*) has been changed. No change will be done in real Entra ID for that.
  - dropping support for `/beta` endpoints in Microsoft Graph API. All endpoints are now using `/v1.0` version.

## [0.4.53](https://github.com/Worklytics/psoxy/releases/tag/v0.4.53)
  - As Microsoft Azure Active Directory has been [renamed](https://learn.microsoft.com/en-us/entra/fundamentals/new-name)
    to Microsoft Entra ID, there is a new connector `msft-entra-id`. Old connector `azure-ad` is deprecated and in case of
    new connection, the new one `msft-entra-id` should be used.

## [0.4.52](https://github.com/Worklytics/psoxy/releases/tag/v0.4.52)
  - BREAKING: default behavior for sub-addressing aka "plus addressing" of emails has changed; the
    proxy previously considered these canonically distinct. Now, the proxy will consider these
    canonically equivalent. As we don't expect plus addressing to be used hris or directory data,
    this should have little impact.  Changes will most likely be in a few edge cases, such as
    emails or calendar invites sent to a sub-address - sender unlikely to be a subaddress, but
    recipient could be.  In such cases, behavior prior to 0.4.52 would cause recipient to appear
    as a distinct mailbox; from 0.4.52 onward, they will be considered the same mailbox; we expect
    this to be behavior that is more in line with user expectations, so although technically
    breaking, we're introducing it without a major version bump.
  - there new option to enable less strict email canonicalization; we strongly recommend new
    customers to enable it, although it is not enabled by default to avoid a breaking change. Set
    `email_canonicalization` to `IGNORE_DOTS` to enable this feature.
  - BREAKING for examples: default value fore `email_canonicalization` in our example repos has been
    set to `IGNORE_DOTS`; if you've previously forked an example, this is not a breaking change. but
    if you fork an example > 0.4.52 and are attempting to migrate a proxy deployment initially built
    with modules or examples from < 0.4.52, you should explicitly add `email_canonicalization = "STRICT"`
    in your `terraform.tfvars`
  - GCP: Existing GCP functions are using *Container Registry* for building their internal docker image where the psoxy code is deployed. However,
    this is [deprecated since May 2023 and starting Feb 2024](https://cloud.google.com/container-registry/docs/deprecations/container-registry-deprecation) it
    is required that functions use *Artifact Registry* instead. All deployments made since this version will use *Artifact Registry*
    default repository for storing all psoxy images. Any previous version before this version will work without any issue.

## [0.4.51](https://github.com/Worklytics/psoxy/releases/tag/v0.4.51)
 - GCP: non-breaking, but noticeable in Terraform plan: `title` attribute of GCP Custom Project
   roles created by our modules are changing to more closely follow conventions GCP uses for its
   built-in roles; as well as prefixing them with your environment ID to group them together
   alphabetically and differentiate in shared project.

## [0.4.50](https://github.com/Worklytics/psoxy/releases/tag/v0.4.50)
  - `todos_as_local_files` properly respected now; if you had it as `false`, you may see some local
    files deleted on your next `terraform apply`.
  - to accommodate this fix, many people will see moves of local_file resources, to append `[0]` to
    the resource ids
  - BREAKING - for AWS Secrets Manager (released in 0.4.47 as 'alpha' feature), these will now
    be prefixed by default with the environment ID, unless a `aws_secrets_manager_path` is set.

## [0.4.48](https://github.com/Worklytics/psoxy/releases/tag/v0.4.48)
  - BREAKING - GitHub Enterprise Server: authentication strategy has changed; you will see creation
    and destruction of some secrets that are used for authentication; you MUST generate new auth
    credentials for your proxy instance. see [`docs/sources/github/README.md`](docs/sources/github/README.md)
    or contact support for assistance.

## [0.4.47](https://github.com/Worklytics/psoxy/releases/tag/v0.4.47)
  - AWS: some moved resources due to refactoring to accommodate option to use AWS Secrets Manager

possibility of breaking due to no longer inferring global SSM parameter prefix?


## [0.4.46](https://github.com/Worklytics/psoxy/releases/tag/v0.4.46)
  - you'll see several `timestamp_static` resources provisioned by terraform; these are simply
    timestamps persisted into state. various example API calls in TODOs/tests are derived from these.
    using persistent value avoids showing changes on every plan/apply.
  - AWS:
    - you'll see encryption config for buckets created by the proxy DESTROYED in your plan. This is
      actually a no-op, as these were actually just setting default encryption; per Terraform docs,
      destroying an `aws_s3_bucket_server_side_encryption_configuration` resource resets the bucket
      to Amazon S3 default encryption. See: https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration
    - this change enables configuration of more sophisticated encryption scenarios via composition.
      see [docs/aws/encryption-keys.md](docs/aws/encryption-keys.md) for more details.


## [0.4.44](https://github.com/Worklytics/psoxy/releases/tag/v0.4.44)
* Microsoft 365 - Outlook calendar: new scopes for fetching Online Meetings have been added to the Entra ID Application
  used for Microsoft 365 Outlook Calendar and the proxy connector.
  A Microsoft 365 with admin rights for Entra ID will need to grant admin consent
  for `OnlineMeetings.Read.All` and `OnlineMeetingArtifact.Read.All` permissions.

* GitHub Enterprise Server: variable `github_api_host` is marked as deprecated and will be removed
  in next major version. Use `github_enterprise_server_host` instead.


## [0.4.43](https://github.com/Worklytics/psoxy/releases/tag/v0.4.43)
 * if you're using the NodeJS test tool, it will be re-installed on your next `terraform apply` due
   to a dependency change.

## [0.4.41](https://github.com/Worklytics/psoxy/releases/tag/v0.4.41)
  * GCP only : Compute Engine API will be enabled in the project. Newer versions of GCP terraform
    provider seem to require this. You may see this in your next `terraform plan`, although it may
    also be a no-op if you already have the API enabled.

## [0.4.36](https://github.com/Worklytics/psoxy/releases/tag/v0.4.36)
  * Microsoft 365 - Azure AD Directory - default rules change to return `proxyAddresses` field for
    users, pseudonymized; needed to match user's past email addresses against other data sources

## [0.4.34](https://github.com/Worklytics/psoxy/releases/tag/v0.4.34)
  * AWS Only: you may see System Manager Parameter description changes; these have no functional
    purpose, just helping provide guidance on function of different secrets.

## [0.4.33](https://github.com/Worklytics/psoxy/releases/tag/v0.4.33)
Changes that may appear in Terraform plans:
 * GCP only: secrets that are managed outside of Terraform will no longer be bound as part of the
   cloud function's environment variables. You will see env changes in some cases, as well as 'moves'
   of the associated IAM grants to make those secrets accessible to the cloud function, as this moves
   up one level in module hierarchy
 * AWS only: removing CORS from lambda urls - not necessary

## [0.4.31](https://github.com/Worklytics/psoxy/releases/tag/v0.4.31)

Changes:
  * due to split of Terraform vs externally-managed secret values. expect:
    - AWS hosted: many moves of AWS Systems Manager Parameter Store parameters. No parameters
      should be created or destroyed.
    - GCP hosted: destruction of GCP Secret versions for externally managed secrets;
      behavior is now that *no* version for such secret will be provisioned by Terraform,
      instead of one with a placeholder value
    - see https://github.com/Worklytics/psoxy/pull/419
  * changes to GCP secret permissions for "writable" secrets. Psoxy instances will need to disable
    old versions of secrets as they rotate, so no require `secretVersionManager` role instead of
    `secretVersionAdder` role granted previously. See https://github.com/Worklytics/psoxy/pull/447

## [0.4.25](https://github.com/Worklytics/psoxy/releases/tag/v0.4.25)


Changes:
  * `environment_name`/`instance_id` REQUIRED for all of `aws-psoxy-*` modules, taking the place of `function_name`; this is only breaking change
    if your Terraform configuration is directly invoking one of these; `modular-examples` have
    been updated to expect it
  * due to refactoring of IAM policy/role names, you may see MANY replacements of these resources in
    AWS; these are just name changes to better group your infrastructure, so should be no-ops
  *


## [0.4.20](https://github.com/Worklytics/psoxy/releases/tag/v0.4.20)

Due to module refactoring, you will need a `terraform init`.

Changes:
  * you may see grants of the role `iam.serviceAccountKeyAdmin` on individual GCP service accounts
    in your Terraform plan. These grants are required to allow terraform to create/manage service
    account keys, which is only needed for service accounts connecting to Google Workspace APIs.
    Previously, this role was a pre-req expected to be granted at the project-level; this more
    granular approach improves security. If you previously granted `iam.serviceAccountKeyAdmin` at
    a GCP Project Level, you can now remove this.


## [v0.4.18](https://github.com/Worklytics/psoxy/releases/tag/v0.4.18)

Changes:
  * if you didn't copy/fork an example you found in `examples-dev` or `examples`, the default
    variable values in those examples have changed and you may see `PSEUDONYMIZE_APP_IDS=true` in
    changes at your Terraform apply. If you have begun production use of your proxy, please warn
    `support@worklytics.co` if you apply this change.

## [v0.4.17](https://github.com/Worklytics/psoxy/releases/tag/v0.4.17)

Changes:
  * you may see bucket lifecycle rules set in your next `terraform apply`; if you wish to customize
    these values, review https://github.com/Worklytics/psoxy/pull/308 https://github.com/Worklytics/psoxy/pull/310

## [v0.4.16](https://github.com/Worklytics/psoxy/releases/tag/v0.4.16)

Highlights:
  * support re-writing bulk object path prefixes when processing https://github.com/Worklytics/psoxy/pull/301
  * release tooling https://github.com/Worklytics/psoxy/pull/300
  * test tool bulk input output base paths https://github.com/Worklytics/psoxy/pull/302
  * use object metadata to avoid potential loop if bulk proxy writes back to input bucket https://github.com/Worklytics/psoxy/pull/303
  * make AWS role optional in test tool https://github.com/Worklytics/psoxy/pull/297


## [v0.4.15](https://github.com/Worklytics/psoxy/releases/tag/v0.4.15)

Changes:
 - you will need a `terraform init`
 - you may see various changes if you used `lookup_table_builders` feature; these are breaking
   changes and your "lookup_table" buckets may be re-built; if this poses a problem for you, contact
   support and we'll help with the `terraform state mv` commands to preserve your existing buckets

eg
```shell
terraform state mv 'module.psoxy.module.psoxy_lookup_tables_builders["lookup-hris"].aws_s3_bucket.output' \
  'module.psoxy.module.lookup_output["lookup-hris"].aws_s3_bucket.output'
```

Fixes:
- the "Lookup" file use-case, supported in our examples through `lookup_table_builders` variable,
  never worked as expected due to S3 limitation, where only 1 of the 2 "event notifications" our
  modules set on a given S3 bucket actually work (race-case as to which). This should be fixed if
  you re-apply your terraform configuration with this version (but bucket will likely be destroyed
  and re-built).


## [v0.4.14](https://github.com/Worklytics/psoxy/releases/tag/v0.4.14)

Changes:
 - heavily refactored `examples`/`examples-dev`; if you're directly using these, rather than having
   made your own copy (as we recommend/describe in 'Getting Started', you may see lots of changes;
   it is NOT recommended you apply these, as some of them will be destructive)
 - you may have to re-install the test tool (`npm install tools/psoxy-test`)


## [v0.4.13](https://github.com/Worklytics/psoxy/releases/tag/v0.4.13)

see https://github.com/Worklytics/psoxy/releases/tag/v0.4.13

## [v0.4.12](https://github.com/Worklytics/psoxy/releases/tag/v0.4.12)

see https://github.com/Worklytics/psoxy/releases/tag/v0.4.12

## [v0.4.11](https://github.com/Worklytics/psoxy/releases/tag/v0.4.11)

## v0.4.14




Features:
 - avoid ENV vars for config paths if default values
 - troubleshooting docs
 - support for encryption SSM parameters with AWS KMS keys
 - sanitized examples for outlook-cal, mail
 - improve GCP connector TODOs
 - defensive HTTP header handling, in case unexpected casing from clients
 - npm test tool support for sending the basic health check
 - MSFT connections authenticated via identity federation, rather than certificates
 - Email owners can be specified for MSFT connections
 - support for adding filter by JSON schema to rules
 - npm test tool support for psoxy instances deployed behind API gateway

Fixes:
  - update NPM dependencies to avoid some vulnerabilities (npm packages are only used for testing;
    not exposed to any external clients)

## v0.4.10

Features:
  - `PATH_TO_SHARED_CONFIG`/`PATH_TO_CONNECTOR_CONFIG` fully supported for AWS SSM Parameter Store
     deployments (this includes our standard AWS examples).  By default, these values are `""` and
     `"PSOXY_GCAL"` for usual case; but if you want to add a prefix/path to your SSM parameters,
     you can set Terraform variable `aws_ssm_param_root_path` for our examples. This is useful if
     your AWS account is multipurpose and will hold more than just Proxy deployment (although that
     is not what we recommend, as accounts create implicit security boundaries around your infra; so
     limiting a single account to a single project is a good practice).
        - `v0.4.9` introduced these, but values with `/` didn't work properly due to how AWS SSM
          interprets them; and our terraform examples didn't support setting them
        - Terraform examples still only envision hierarchy, where you locate all your proxy-related
          parameters under a single path (eg, `/corp_it/worklytics/`, with parameters needed by
          all lambdas at that top level; and parameters needed by a specific lambda under a subpath
          named for that lambda, eg `/corp_it/worklytics/PSOXY_GCAL_`; in `v0.5`, we will make these
          distinct.
  - `PATH_TO_SHARED_CONFIG`/`PATH_TO_CONNECTOR_CONFIG` should work in GCP Secret Manager deployments
     too, but is not yet supported throughout our Terraform examples.

## v0.4.9

Breaking Changes: (at least, somewhat breaking)
- Behavior of `aws-ssm-secrets` module changed such that changes to parameter values will NOT be
  ignored. If you've changed these values outside of Terraform, you should use a `terraform import`
  to get your value and potentially modify Terraform config.  (this convenience feature allowed
  users to directly fill SSM secret values, while avoid overwriting them with Terraform defaults;
  but gave false sense that the new values won't be persisted in your Terraform state - they will.
  Always treat your Terraform state as equivalently sensitive to any of these secrets, such as API
  keys.)
- the base examples (`aws-google-workspace`, `gcp-google-workspace`) no longer provision GCP
  project; they depend on it already existing. If you're directly using either of these examples,
  you MUST avoid destroying the Google project by doing one of the following before you next
  Terraform apply:
    - aws-google-workspace : `terraform state rm google_project.psoxy-google-connectors`
    - gcp-google-workspace : `terraform state rm google_project.psoxy-project`

Features:
- Updated GCP example with support for using secrets and specs from connectors module and for using
  and refreshing authentication tokens from GCP SecretManager.
- From `gcp` module, output variables `salt_secret_id` and `salt_secret_version_number` have been
  marked as deprecated,  and they will be removed on next version. Instead, use `secrets` output
  variable with the right secrets to use when populating the function.
- For same reason, `gcp-proxy-api` will not use `salt_secret_id` and `salt_secret_version_number`
  input variables, they are going to be  dropped in next version. Use `secret_bindings` instead
  for providing any secret that needs to be used by the function.
- values passed for GCP folder ID, GCP org ID, GCP billing account to the examples
  (`aws-google-workspace`, `gcp-google-workspace`) are now ignored and will be removed in next
  major version; but if you currently pass values for these, nothing actually break. Just note
  that changing them will not update these attributes of your GCP project, as per above it's no
  longer managed by Terraform.

## v0.4.8

  - v0.4.8 introduces simplified examples, with a single cloud module dependency. if your Terraform
    configuration is based on an example from an earlier version, and you wish to migrate to this
    new structure, append contents of `migration-v0.4.8.tf` to your `main.tf` and apply it. You can
    revert this change after one successful apply.
  - AWS IAM roles/policies have been renamed; you may see many deletes/creates, but should be no
    effective changes
  - an unneeded SSM Parameter AWS policy has been removed; it is superceded by more granular policies
    created in v0.4.6

## v0.4.7

Upgrade Notes:
  - secret management has been refactored; you may see indications of some secrets being moved, or
    even destroyed and recreated. If you plan shows SALT or ENCRYPTION_KEY as being destroyed,
    **DO NOT** apply the plan and contact Worklytics support for assistance.

# Planned

## 0.5 *future, subject to change!!*
- RULES only via config management, never env variable
- Eliminate "fall-through" configs.
    - `PATH_TO_SHARED_CONFIG` - env var that locates shared parameters within the config store.
    - `PATH_TO_CONNECTOR_CONFIG` - env var that locates connector-specific parameters within the
      config store.
- Expect distinct paths for the shared and connector scopes, to support more  straight-forward IAM
  policies.
    - eg, `PSOXY_SHARED` and `PSOXY_GCAL`, to allow IAM policies such as "read `PSOXY_SHARED*`" and
      "read+write `PSOXY_GCAL*`" (if shared secrets have common prefix with connector secrets,
      then wildcard policy to read shared also grants read of secrets across all connectors)
- keys/salts per value kind (PII, item id, etc)
