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

`workload_identity_federation` calls IAM `signJwt`. That API does not take an algorithm. Google signs with the service account's managed key. RSA and ECDSA are not quantum-resistant at any size, and there is no stronger choice on `signJwt` today. A downloaded `service_account_key` logs once per instance when the key is a smaller classical size (RSA below 3072 bits, or a curve other than P-384). RSA-3072 and P-384 are larger classical keys, not quantum-resistant ones. The migration path off the JSON key is `workload_identity_federation`.

See [Google Workspace](../../../docs/sources/google-workspace/README.md) for the opt-in snippet, which provisioner roles are required vs no longer needed, and the matching `psoxy-constants` outputs.
