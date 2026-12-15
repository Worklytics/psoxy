# Quantum Readiness

This note is for people deploying Psoxy. It describes which cryptographic choices are already appropriate against a cryptographically relevant quantum computer, and what a deployment must do so that new installs meet that bar. The proxy does not implement a key-encapsulation mechanism or a signature scheme. Outbound TLS uses the Java runtime. Signing keys are cloud KMS keys.

## Already Quantum-Appropriate

Reversible pseudonyms are ciphertext under AES-256-CBC (`AES/CBC/PKCS5Padding`). The proxy does not encrypt identifiers with RSA, an elliptic curve, or ML-KEM. It derives the AES key with PBKDF2-HMAC-SHA256 (65,536 iterations, 256-bit output). A 256-bit AES key is the symmetric choice that still offers a 128-bit margin under Grover's algorithm, which is the usual post-quantum bar for data encryption. The SHA-256 hash used for deterministic pseudonyms is not a public-key algorithm.

AWS encryption at rest, when you follow [Encryption Keys in AWS](aws/encryption-keys.md), is an `aws_kms_key` with no key spec. The AWS default is `SYMMETRIC_DEFAULT`, which is AES-256-GCM. That key encrypts data. It is not a signing key. Leave it symmetric. The example policy on that page allows `Encrypt`, `Decrypt`, and `GenerateDataKey`, which an asymmetric key cannot serve.

On GCP, `PSOXY_ENCRYPTION_KEY` is a Secret Manager secret with no customer-managed encryption key. Google-managed encryption for that secret is AES-256. These modules do not create an asymmetric Cloud KMS key for it.

When `aws_ssm_key_id` is omitted, SSM parameters are encrypted with the AWS-managed key `alias/aws/ssm`, which is also AES-256.

## What a Deployment Must Do

### Stay on the java25 Runtime and TLS 1.3

The AWS Lambda modules and the GCP Cloud Functions modules set the runtime to `java25`. Outbound calls to data-source APIs use `SSLContext.getInstance` with the configured protocol. The default is TLS 1.3. The proxy does not set `jdk.tls.namedGroups` and does not call `SSLParameters.setNamedGroups`, so the client offers the named groups that Java build enables by default.

Keep that runtime. Do not pin an older Java runtime, and do not set a named-group list in the function configuration. OpenJDK 25.0.5 enables the hybrid group `X25519MLKEM768` by default for TLS 1.3 and offers it first, together with a client key share for `x25519`. `SecP256r1MLKEM768` and `SecP384r1MLKEM1024` are implemented and are not enabled by default. A `java25` image built from an OpenJDK update older than 25.0.5 does not offer `X25519MLKEM768`. This repository selects the `java25` runtime and does not pin the image's patch level. AWS and Google choose when their `java25` images include OpenJDK 25.0.5 or newer. This document does not state a date for that image update.

Leave `TLS_VERSION` unset, or set it to `TLSv1.3`. Setting `TLSv1.2` selects a protocol that cannot carry `X25519MLKEM768`. See [TLS Version](configuration/tls.md).

Inbound TLS is the platform's. API Gateway, Cloud Run, Cloud Functions, and the external load balancer do not get a named group from these modules. Their key exchange moves when the platform moves it.

### New Installs, without Replacing Keys Already Stored

Applying this version does not rotate a pseudonym encryption secret, replace a webhook KMS key version, or replace an existing self-signed load balancer key. Terraform ignores the attributes that would force that replacement. A plan that destroys `random_password.encryption_key`, `random_password.pseudonym_encryption_key`, `tls_private_key.api_proxy`, or a webhook `aws_kms_key` / `google_kms_crypto_key` is not what this change intends. Stop and check before you apply. To rotate the pseudonym encryption key on purpose, replace that password resource and apply again. In the shipped examples the address is `module.psoxy.module.psoxy.random_password.encryption_key` on AWS and `module.psoxy.module.psoxy.random_password.pseudonym_encryption_key` on GCP. On GCP also replace `module.psoxy.module.psoxy.google_secret_manager_secret_version.pseudonym_encryption_key_initial_version`, because that version ignores `secret_data` and will not pick up a new password on its own. `terraform apply -replace='<address>'` does this. `terraform taint <address>` and then `terraform apply` does the same. Confirm the addresses with `terraform state list`. Reversible pseudonyms already issued will not decrypt after the new key is in use.

**Pseudonym encryption secret.** A fresh install stores a 44-character random secret drawn from letters, digits, and the provider's default special characters. That string has more than 256 bits of entropy. The proxy still derives an AES-256 key from it with PBKDF2-HMAC-SHA256, so the cipher stays AES. An existing secret stays at whatever length it was created with, including the older 32-character value, and still decrypts pseudonyms already issued. You can also set the secret to `aes256:` followed by the standard Base64 form of exactly 32 bytes. That value is the AES-256 key itself and is not passed through PBKDF2. A 32-character password is never read that way, because the Base64 form of 32 bytes does not fit in what remains of that password.

**External API load balancer, self-signed certificate.** When no domain is set, a new install generates an RSA-3072 key. An existing key is left at the size it was created with. A deployment that sets a domain uses a Google-managed Certificate Manager certificate. Certificate Manager chooses that leaf key. These modules do not record its algorithm.

**Webhook signing keys.** A new key defaults to RSA-3072: `RSA_3072` on AWS and `RSA_SIGN_PKCS1_3072_SHA256` on GCP. Signatures stay RS256 (RSASSA-PKCS1 v1.5 with SHA-256), which is what the proxy verifies. `RSA_2048` and `RSA_4096` are still accepted if you set `key_spec`. An existing KMS key and its versions are not replaced. This is a larger RSA modulus, not ML-DSA. Cloud KMS performs the signature. The proxy does not.

**Private CA sketch.** The example in the development document for a Private CA uses `EC_P384_SHA384` (P-384 with SHA-384). That block is documentation. Applying your own copy is what creates the CA. These modules do not apply it.

## What Not to Add

Do not add a hand-rolled ML-KEM, ML-DSA, or other post-quantum primitive to the proxy or to a connector. Use the Java runtime's TLS defaults and the KMS algorithms above.
