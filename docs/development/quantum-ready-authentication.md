# Quantum-ready authentication

A signature is quantum-ready when its key size and algorithm are, not because of which authentication strategy produced it. A strategy is deprecated only when this repository already marks it deprecated.

RSA-3072 or larger, NIST P-384, and ML-DSA are the quantum-ready choices. RSA moduli below 3072 bits, every other curve, and the JOSE algorithms `RS256`, `PS256`, and `ES256` are deprecated as not quantum-ready. The proxy logs one warning the first time an instance signs with one of those, except a GitHub App assertion, which does not warn. `OncePerInstanceLogger` keeps the message in process memory (`ConcurrentHashMap.newKeySet()`), so a later request on that Lambda or Cloud Function instance does not log it again. A new instance logs once after a cold start. The message names the JOSE algorithm and, when the private key is already in hand, the JCA modulus or field size. It does not include key bytes.

## What logs a warning

| Observed key or algorithm | Warning |
| --- | --- |
| RSA modulus below 3072 bits | yes |
| RSA-3072 or larger with `PS384`, `PS512`, `RS384`, or `RS512` | no |
| NIST P-384 with `ES384` | no |
| P-256, P-521, or any other curve | yes |
| `RS256`, `PS256`, or `ES256` | yes, except a GitHub App assertion, which does not warn |
| ML-DSA | no. This proxy does not sign ML-DSA yet. Microsoft, GitHub, and Google do not accept it on these assertions. |

## OAuth client assertions

`CLIENT_ASSERTION_ALGORITHM` selects the JWT `alg` on the `jwt_assertion` flow when it is set (`RS256`, `RS384`, `RS512`, `PS384`, `ES256`, `ES384`, or `ES512`). When it is unset, the proxy reads the private key. A P-256, P-384, or P-521 key selects `ES256`, `ES384`, or `ES512`. An RSA private key only identifies itself as RSA (`rsaEncryption`); it does not name a hash or RSA-PSS, and the certificate signature algorithm is not in that PEM, so the alg stays `RS256`. Signing calls `JsonWebSignature.signUsingRsaSha256` for `RS256` and Java `Signature` for the others. ECDSA uses `SHA256withECDSAinP1363Format`, `SHA384withECDSAinP1363Format`, and `SHA512withECDSAinP1363Format`, so the JWT signature is the fixed-width `R || S` encoding JWS requires. `ES256`, `ES384`, and `ES512` require the named curves P-256, P-384, and P-521. This code does not implement its own RSA or ECDSA.

Microsoft Entra accepts those algorithms on a client assertion. The supported Entra path is still federated credentials (`WorkloadIdentityFederationGrantTokenRequestBuilder`, module `azuread-federated-credentials`). The certificate module `azuread-local-cert` stays deprecated for that reason. `local-cert.sh` and `local-cert-standalone.sh` now generate the certificate with `openssl req -newkey rsa:3072`. Microsoft's `x5t` header remains the certificate SHA-1 thumbprint Microsoft requires.

The `client_secret` flow does not sign an assertion and does not warn.

## GitHub App private keys

GitHub App authentication is the only option for this connector. [GitHub requires the App JWT to use RS256](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-json-web-token-jwt-for-a-github-app), and GitHub generates the private key from the App settings page. Customers cannot upload a P-384 or ML-DSA key. Setting `CLIENT_ASSERTION_ALGORITHM` to anything other than `RS256` makes this proxy refuse the assertion, because GitHub rejects it.

The instance does not warn. GitHub has not published another App JWT algorithm or a stronger App key, so there is nothing to deprecate yet. The customer docs note that they leave `CLIENT_ASSERTION_ALGORITHM` unset and replace `PRIVATE_KEY` when GitHub offers an RSA-3072 or stronger key.

## Google Workspace

`workload_identity_federation` (`GcpIamSignJwtAuthStrategy`, Terraform `api_client_auth_method = workload_identity_federation`) is how a deployment avoids a downloaded key. IAM `signJwt` does not accept an algorithm or a key size. Google signs with the service account's managed key. We expect Google to move that managed key to RSA-3072, P-384, or ML-DSA. This proxy does not warn on `signJwt`, because customers cannot select the key here.

`service_account_key` (`GoogleCloudPlatformServiceAccountKeyAuthStrategy`) signs with the RSA key inside a downloaded JSON file. Google Cloud chooses that key's size. The instance logs once when `SERVICE_ACCOUNT_KEY` is set and the modulus is below 3072 bits or the curve is not P-384. A key that is already RSA-3072 or larger, or P-384, does not warn. Application-default credentials, used when that secret is unset, do not warn. The migration path off a downloaded key is `workload_identity_federation`, not a different `alg` on the JSON key.
