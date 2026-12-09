# Non-preferred authentication

Two authentication strategies are kept for existing deployments and are not the path going forward. Lack of quantum readiness is part of why.

The proxy logs one warning the first time an instance uses one of them. The set of messages already logged is process memory (`ConcurrentHashMap.newKeySet()`), so a later request on that Lambda or Cloud Function instance does not log the same message again. A new instance logs once after a cold start. The warning names the algorithm and, when the private key is already in hand, the JCA modulus or field size. It does not include key bytes.

Quantum-ready choices for a signature this proxy would select are an explicit RSA-3072 key, NIST P-384, or ML-DSA. These strategies do not select any of those.

## OAuth client assertions (RS256, no key-size check)

`ClientCredentialsGrantTokenRequestBuilder` (JWT assertion flow) and `CertificateGrantTokenRequestBuilder` (GitHub certificate grant, which subclasses it) set `alg` to `RS256` and sign with `JsonWebSignature.signUsingRsaSha256`. The PEM parser accepts PKCS#1 and PKCS#8 and does not read the modulus size before signing. A customer-supplied RSA key of any size is accepted.

The deprecated `azuread-local-cert` module still generates that key with `openssl req -newkey rsa:2048` (`local-cert.sh`, `local-cert-standalone.sh`). Microsoft's `x5t` header remains the certificate SHA-1 thumbprint Microsoft requires.

The `client_secret` credential flow on the same builder does not sign an assertion. Microsoft connectors that use federated credentials (`WorkloadIdentityFederationGrantTokenRequestBuilder`, module `azuread-federated-credentials`) are the supported Entra path and are unchanged.

## Google signJwt and the downloaded service-account key

`GcpIamSignJwtAuthStrategy` (`gcp_iam_sign_jwt`, Terraform `workload_identity_federation`) calls IAM Credentials `signJwt`. This code does not set `alg` or a key size. Google signs with the service account's managed key, which is unspecified RSA (historically RS256).

`GoogleCloudPlatformServiceAccountKeyAuthStrategy` (`gcp_service_account_key`) passes a downloaded JSON key to `ServiceAccountCredentials`. This repo does not generate that key and does not require an algorithm. The warning runs only when `SERVICE_ACCOUNT_KEY` is present, after Google's library has parsed it, and includes the observed size. Application-default credentials, used when that secret is unset, are a different path and do not log this warning.

`workload_identity_federation` is still how a deployment avoids storing a downloaded key. Neither strategy selects RSA-3072, P-384, or ML-DSA, which is part of why both are non-preferred.
