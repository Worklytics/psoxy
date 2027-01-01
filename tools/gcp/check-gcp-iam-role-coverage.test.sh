#!/bin/bash
# Fixture tests for tools/gcp/check-gcp-iam-role-coverage.sh.
# These do not call gcloud or terraform.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CHECK="${ROOT}/tools/gcp/check-gcp-iam-role-coverage.sh"
WORK="$(mktemp -d)"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

printf 'roles/a\tx.y.get\nroles/a\tx.y.list\nroles/b\tz.googleapis.com/w.create\n' > "${WORK}/role-perms.tsv"

cat > "${WORK}/ok.json" <<'JSON'
{
  "required_gcp_roles_to_provision_host": {"value": {"roles/a": {}, "roles/b": {}}},
  "required_gcp_perms_to_provision_host": {"value": ["x.y.get", "z.w.create"]}
}
JSON
"$CHECK" --outputs-json "${WORK}/ok.json" --role-permissions-file "${WORK}/role-perms.tsv" > "${WORK}/ok.out" \
  || fail "covered permissions were rejected"
grep -q 'Checked 1 role/permission groups' "${WORK}/ok.out" || fail "success message missing"

cat > "${WORK}/bad.json" <<'JSON'
{
  "required_gcp_roles_to_provision_host": {"value": {"roles/a": {}}},
  "required_gcp_perms_to_provision_host": {"value": ["x.y.get", "z.w.create"]}
}
JSON
set +e
"$CHECK" --outputs-json "${WORK}/bad.json" --role-permissions-file "${WORK}/role-perms.tsv" > "${WORK}/bad.out" 2> "${WORK}/bad.err"
status=$?
set -e
[[ "$status" -eq 1 ]] || fail "uncovered permission exited ${status}, expected 1"
grep -q 'z.w.create' "${WORK}/bad.err" || fail "uncovered permission was not named"
grep -q 'required_gcp_roles_to_provision_host' "${WORK}/bad.err" || fail "roles output was not named"

printf 'ok\n'
