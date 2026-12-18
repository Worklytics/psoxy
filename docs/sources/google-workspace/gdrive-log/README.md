# Google Drive Audit Log

**Connector ID:** `gdrive-log`

**Availability:** Beta

Please review the [Google Workspace&trade; README](../README.md) for general information applicable to
all Google Workspace connectors.

This connector pulls Drive events from the Google Workspace audit log (Reports API), rather than listing files, revisions, and permissions via the Drive files API as the [`gdrive`](../gdrive/README.md) connector does.

It also reads **metadata** (`files.get`, `drives.get`) for the files, folders, and shared drives that appear in the audit log, to get their type and their folder / shared drive containment. It never reads file content, revisions, permissions, or comments.

## Caveats

Relative to [`gdrive`](../gdrive/README.md), this source includes additional activity types that the Drive files API does not expose as an event stream — for example views, comments, downloads, and previews, in addition to creates, edits, and sharing changes.

The tradeoff is lookback. Google retains Drive audit-log events for about **6 months** (180 days). Older activity is not available from the Reports API, even if the files themselves still exist. Historical collaboration that predates that window is better covered by the files API connector.

Activity records can include the actor's client IP, which is often a residential address. Those values are hashed with the `hashIp` transform (emitted as `t~...` tokens), not passed through in the clear.

See Google's [Drive activity report](https://developers.google.com/workspace/admin/reports/v1/guides/manage-audit-drive) and [data retention](https://support.google.com/a/answer/7061566) documentation.

## Required OAuth Scopes

- `admin.reports.audit.readonly` - Drive events from the audit log
- `drive.metadata.readonly` - metadata of the files, folders, and shared drives referenced by those events

For Domain-wide Delegation in the Google Workspace Admin console, paste the following comma-separated list into the **Scopes** field:

```
https://www.googleapis.com/auth/admin.reports.audit.readonly,https://www.googleapis.com/auth/drive.metadata.readonly
```

## Required GCP APIs

Enable the following APIs in the GCP project where you provision the OAuth client:

- `admin.googleapis.com` (Admin SDK API)
- `drive.googleapis.com` (Google Drive API)

## Sanitization

- Audit log: user emails and Google account ids are pseudonymized; event parameters outside an allow-list, document titles, labels, and display names are redacted; client IPs are hashed. Actor and owner emails are pseudonymized reversibly, so that Worklytics can request file metadata as those users through the proxy.
- File / folder metadata (`GET /drive/v3/files/{fileId}`): names, descriptions, user display names and photos, and embedded permissions are redacted; user emails are pseudonymized (reversibly, as above).
- Shared drive metadata (`GET /drive/v3/drives/{driveId}`): names and background images are redacted.

## Examples

- [Example Rules](gdrive-log.yaml)
- Example Data:
  - [original/drive-activities.json](example-api-responses/original/drive-activities.json) |
    [sanitized/drive-activities.json](example-api-responses/sanitized/drive-activities.json)
  - [original/file.json](example-api-responses/original/file.json) |
    [sanitized/file.json](example-api-responses/sanitized/file.json)
  - [original/folder.json](example-api-responses/original/folder.json) |
    [sanitized/folder.json](example-api-responses/sanitized/folder.json)
  - [original/drive.json](example-api-responses/original/drive.json) |
    [sanitized/drive.json](example-api-responses/sanitized/drive.json)


---
Google Workspace&trade; and related marks are trademarks of Google LLC.
Worklytics&trade; is a trademark of Worklytics, Corp.
