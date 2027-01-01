#!/bin/bash
# Confirm each psoxy-constants GCP role group actually grants the permissions listed
# for the same purpose (eg required_gcp_roles_to_provision_host grants every permission in
# required_gcp_perms_to_provision_host). Customers grant either the roles or a custom role
# built from the permissions; both must work.
#
# Role permissions come from `gcloud iam roles describe` (predefined roles; no project needed).
#
# Usage:
#   ./tools/gcp/check-gcp-iam-role-coverage.sh
#
# Tests pass fixture files and do not call gcloud or terraform:
#   ./tools/gcp/check-gcp-iam-role-coverage.sh \
#     --outputs-json outputs.json --role-permissions-file role-perms.tsv
#   outputs.json:        `terraform output -json` of the module
#   role-perms.tsv:      lines "roles/x<TAB>permission"

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="${ROOT}/infra/modules/psoxy-constants"

COLORSCHEME_SH="${ROOT}/tools/set-term-colorscheme.sh"
if [ -f "$COLORSCHEME_SH" ]; then
  # shellcheck source=../set-term-colorscheme.sh
  source "$COLORSCHEME_SH"
else
  ERR='\033[0;31m'; SUCCESS='\033[0;32m'; WARN='\033[1;33m'; INFO='\033[0;34m'; CODE='\033[0;36m'; NC='\033[0m'
fi

# roles output <TAB> permissions output [<TAB> base roles output], for groups that have both.
# Base roles are granted alongside the group (GCP host features are added on top of the host's
# core roles), so they count towards coverage.
PAIRS=(
  "required_gcp_roles_to_provision_host	required_gcp_perms_to_provision_host"
  "required_gcp_roles_to_provision_host_core	required_gcp_perms_to_provision_host_core"
  "required_gcp_roles_to_provision_webhook_collectors	required_gcp_permissions_to_provision_webhook_collectors	required_gcp_roles_to_provision_host_core"
  "required_gcp_roles_to_provision_webhook_auth_keys	required_gcp_permissions_to_provision_webhook_auth_keys	required_gcp_roles_to_provision_host_core"
  "required_gcp_roles_to_use_async_api	required_gcp_permissions_to_use_async_api	required_gcp_roles_to_provision_host_core"
  "required_gcp_roles_to_use_external_api_alb	required_gcp_permissions_to_use_external_api_alb	required_gcp_roles_to_provision_host_core"
  "required_gcp_roles_to_provision_google_workspace_source	required_gcp_permissions_to_provision_google_workspace_source_base"
  "required_gcp_roles_to_provision_google_workspace_source_with_sa_keys	required_gcp_permissions_to_provision_google_workspace_source"
  "required_gcp_roles_to_provision_google_workspace_source_with_wif	required_gcp_permissions_to_provision_google_workspace_source_with_wif"
)

# Permissions listed for custom roles that the role groups intentionally don't grant.
#  - cloudfunctions.functions.setIamPolicy: psoxy sets invoker IAM on the Cloud Run service (run.admin),
#    not the function. TODO(0.8): drop it from required_gcp_perms_to_provision_host(_core).
#  - iam.serviceAccounts.actAs: granting it through a project role would let the principal act as every
#    service account in the project. Instead psoxy grants the terraform principal Service Account User
#    on each service account it deploys as (tf_runner_act_as* in modules/gcp, gcp-proxy-api, ...),
#    which Service Account Admin (iam.serviceAccounts.setIamPolicy) allows. A custom role built from the
#    permission list gets it project-wide; that's the list's choice, not something the roles need.
KNOWN_UNCOVERED=(
  "cloudfunctions.functions.setIamPolicy"
  "iam.serviceAccounts.actAs"
)

OUTPUTS_JSON=""
ROLE_PERMS_FILE=""

usage() {
  printf 'Usage: %s [--outputs-json FILE] [--role-permissions-file FILE]\n' "$0"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --outputs-json) OUTPUTS_JSON="${2:-}"; shift 2 ;;
    --role-permissions-file) ROLE_PERMS_FILE="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) printf "${ERR}Unknown argument: %s${NC}\n" "$1" >&2; usage >&2; exit 2 ;;
  esac
done

WORK="$(mktemp -d)"
cleanup() { [[ "${KEEP_TMP:-}" == 1 ]] || rm -rf "$WORK"; }
trap cleanup EXIT

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf "${ERR}%s is required.${NC}\n" "$1" >&2
    exit 1
  fi
}

require_cmd jq

if [[ -z "$OUTPUTS_JSON" ]]; then
  require_cmd terraform
  OUTPUTS_JSON="${WORK}/outputs.json"
  export TF_DATA_DIR="${WORK}/tfdata"
  export TF_IN_AUTOMATION=1
  printf "${INFO}Reading outputs from psoxy-constants.${NC}\n"
  terraform -chdir="$MODULE" init -backend=false -input=false -no-color >/dev/null
  terraform -chdir="$MODULE" apply -auto-approve -input=false -no-color \
    -state="${WORK}/terraform.tfstate" -backup="${WORK}/terraform.tfstate.backup" >/dev/null
  terraform -chdir="$MODULE" output -json -no-color -state="${WORK}/terraform.tfstate" > "$OUTPUTS_JSON"
fi

if [[ -z "$ROLE_PERMS_FILE" ]]; then
  require_cmd gcloud
  ROLE_PERMS_FILE="${WORK}/role-perms.tsv"
  : > "$ROLE_PERMS_FILE"
  for pair in "${PAIRS[@]}"; do
    IFS=$'\t' read -r r _ b <<< "$pair"
    jq -r --arg r "$r" --arg b "${b:-}" '(.[$r].value // {}), (if $b == "" then {} else (.[$b].value // {}) end) | keys[]' "$OUTPUTS_JSON"
  done | sort -u | while IFS= read -r role; do
    if ! perms="$(gcloud iam roles describe "$role" --format='value(includedPermissions)' --quiet)"; then
      printf "${ERR}gcloud iam roles describe %s failed.${NC}\n" "$role" >&2
      exit 1
    fi
    tr ';' '\n' <<< "$perms" | sed '/^$/d' | sed "s|^|${role}\t|" >> "$ROLE_PERMS_FILE"
  done
fi

failed=0
checked=0
for pair in "${PAIRS[@]}"; do
  IFS=$'\t' read -r roles_output perms_output base_output <<< "$pair"
  if ! jq -e --arg r "$roles_output" --arg p "$perms_output" 'has($r) and has($p)' "$OUTPUTS_JSON" >/dev/null; then
    printf "${WARN}Skipping %s / %s: output missing.${NC}\n" "$roles_output" "$perms_output"
    continue
  fi
  jq -r --arg r "$roles_output" --arg b "${base_output:-}" \
    '(.[$r].value), (if $b == "" then {} else (.[$b].value // {}) end) | keys[]' "$OUTPUTS_JSON" | sort -u > "${WORK}/roles"
  jq -r --arg o "$perms_output" '.[$o].value[]' "$OUTPUTS_JSON" | sort -u > "${WORK}/wanted"
  # Some predefined roles list permissions under the newer "SERVICE.googleapis.com/resource.verb"
  # name (eg iam.googleapis.com/workloadIdentityPools.create); the constants use the equivalent
  # "SERVICE.resource.verb" (iam.workloadIdentityPools.create). Compare on the latter.
  awk -F '\t' 'NR == FNR { roles[$1] = 1; next } ($1 in roles) { print $2 }' \
    "${WORK}/roles" "$ROLE_PERMS_FILE" \
    | sed -E 's|^([a-z0-9]+)\.googleapis\.com/|\1.|' | sort -u > "${WORK}/granted"
  printf '%s\n' "${KNOWN_UNCOVERED[@]}" | sort -u > "${WORK}/known"
  comm -23 "${WORK}/wanted" "${WORK}/granted" | comm -23 - "${WORK}/known" > "${WORK}/missing" || true
  checked=$((checked + 1))
  if [[ -s "${WORK}/missing" ]]; then
    failed=1
    printf "${ERR}%s%s does not grant %s permission(s) listed in %s:${NC}\n" \
      "$roles_output" "${base_output:+ (with $base_output)}" "$(wc -l < "${WORK}/missing" | tr -d ' ')" "$perms_output" >&2
    sed "s/^/  /" "${WORK}/missing" >&2
  fi
done

if [[ "$failed" -ne 0 ]]; then
  printf "Add a role that grants them to the roles output, or remove them from the permissions output if not needed.\n" >&2
  exit 1
fi

printf "${SUCCESS}Checked %s role/permission groups from psoxy-constants; each role group grants its listed permissions.${NC}\n" "$checked"
