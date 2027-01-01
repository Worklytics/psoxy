output "builder_sa_id" {
  value       = "projects/${var.project_id}/serviceAccounts/${local.builder_sa_email}"
  description = "The fully-qualified ID of the builder service account used for Cloud Functions."

  # functions built as this SA need the terraform principal to be able to act as it first
  depends_on = [google_service_account_iam_member.tf_runner_act_as_builder]
}
