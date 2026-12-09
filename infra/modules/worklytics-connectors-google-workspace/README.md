# worklytics-connectors

Connector specs + authentication / authorization for all Worklytics connectors that depend on the
Google terraform provider, as this depends on having `gcloud` installed and authenticated in the
environment running `terraform` commands.

NOTE: this module references the `google` provider, which depends on having GCloud CLI installed and
authenticated. If the environment where you're running Terraform does not have an authenticated
`gcloud` CLI, you will get errors even if no resources from this provider is are actually used by
your Terraform configuration.

If you are not using Google Workspace sources, DELETE or comment out all invocations of this
module from your Terraform configuration to avoid these errors.

Set `google_workspace_connector_settings.api_client_auth_method` to `workload_identity_federation` on this module to provision keyless DWD (IAM `signJwt`) instead of downloaded service-account keys. Pass `host_platform_id` (`AWS` or `GCP`); AWS also needs `aws_account_id`.

Both `service_account_key` and `workload_identity_federation` are non-preferred in part because they are not quantum-ready. The downloaded JSON key is unspecified RSA. IAM `signJwt` uses Google's managed service-account key and this proxy does not set an algorithm or size (unspecified RSA, historically RS256), rather than RSA-3072, P-384, or ML-DSA. The proxy logs that once per instance.

See [Google Workspace](../../../docs/sources/google-workspace/README.md) for the opt-in snippet, which provisioner roles are required vs no longer needed, and the matching `psoxy-constants` outputs.
