#!/bin/bash
# generate keys for MSFT connectors; adapted from Worklytics node script to do this, with output
# formatted to be consumed by Terraform via `data "external" {}`
# example usage: ./local-cert.sh "/C=US/ST=New York/L=New York/CN=www.worklytics.co" 30
SUBJECT=$1
TTL=$2

# avoid conflict if building multiple connectors concurrently
RAND_ID=`echo $RANDOM | md5 | head -c 20`
KEY_FILE=key_${RAND_ID}.pem
KEY_FILE_PKCS8=key_pkcs8_${RAND_ID}.pem
CERT_FILE=cert_${RAND_ID}.pem

# RSA-2048. The proxy signs this key as RS256 and does not check the modulus size.
# That is unspecified RSA rather than RSA-3072, P-384, or ML-DSA, and is part of why
# this deprecated script is not the path going forward.
openssl req -x509 -newkey rsa:2048 -subj "${SUBJECT}" -keyout $KEY_FILE -out $CERT_FILE -days $TTL -nodes >/dev/null 2>&1
openssl pkcs8 -nocrypt -in $KEY_FILE  -inform PEM -topk8 -outform PEM -out $KEY_FILE_PKCS8 >/dev/null 2>&1
# Stdout stays the JSON object Terraform reads. This warning is once per run, on stderr.
if [ -f "$CERT_FILE" ]; then
  printf '%s\n' "WARNING: generated certificate is RSA-2048. The proxy signs client assertions as RS256 and does not check the key size. Quantum-ready choices are an explicit RSA-3072, P-384, or ML-DSA key. Lack of quantum readiness is part of why this script is deprecated." >&2
fi

#CERT_DER=`openssl x509 -in $CERT_FILE -outform DER | base64`
FINGERPRINT_RESULT=`openssl x509 -in $CERT_FILE -noout -fingerprint -sha1`
# output as JSON
OUTPUT_JSON="{\"cert\": \"`cat $CERT_FILE | base64`\",\"key_pkcs8\": \"`cat $KEY_FILE_PKCS8 | base64`\",\"fingerprint\":\"${FINGERPRINT_RESULT}\"}"
echo "$OUTPUT_JSON"

# cleanup
rm $CERT_FILE
rm $KEY_FILE
rm $KEY_FILE_PKCS8
