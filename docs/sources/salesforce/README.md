# Salesforce

**Connector ID:** `salesforce`

**Availability:** GA

## Examples

- [Example Rules](salesforce.yaml)
- Example Data : [original/accounts.json](example-api-responses/original/accounts.json) |
  [sanitized/accounts.json](example-api-responses/sanitized/accounts.json)

See more examples in the `docs/sources/salesforce/example-api-responses` folder
of the [Psoxy repository](https://github.com/Worklytics/psoxy).

## Steps to Connect

Before running the example, you have to populate the following variables in terraform:

- `salesforce_domain`. This is the [domain](https://help.salesforce.com/s/articleView?id=sf.faq_domain_name_what.htm&type=5) your instance is using.
- `salesforce_example_account_id`: An Account Id (`{ANY_ACCOUNT_ID}`) used only in example test calls (`GET .../composite/sobjects/Account?ids={ANY_ACCOUNT_ID}`).

1. Create a [Salesforce local external client app](https://help.salesforce.com/s/articleView?id=xcloud.create_a_local_external_client_app.htm&type=5):
    - The app is only used within your own Salesforce org, so its "Distribution State" MUST be **Local** (do not package it for distribution)
    - Ensure "Enable OAuth" is checked
    - "Callback URL" MUST be filled; can be anything as not required in this flow, but required to be set by Salesforce. Something dummy like `http://localhost` will work
    - Select following OAuth scopes:
        - Manage user data via APIs (`api`)
        - Access Connect REST API resources (`chatter_api`)
        - Access content resources (`content`)
        - Perform ANSI SQL queries on Customer Data Platform data (`cdp_query_api`)

      Perform requests at any time (`refresh_token`, `offline_access`) is **NOT** required. The proxy
      uses the Client Credentials flow: it exchanges the Consumer Key/Secret for a short-lived access
      token, which is the only token it stores. No refresh token is requested or stored.

   Apart from Salesforce instructions above, please review the following:

    - Application MUST be marked with "Enable Client Credentials Flow"
    - You MUST assign a user for Client Credentials. A user with a valid `Salesforce License` should be enough. Also, user should have a [Permission Set](https://help.salesforce.com/s/articleView?id=platform.perm_sets_overview.htm&type=5) with following permissions:
        - `Access Activities`: For reading Tasks, Events, Calendar and Emails.
        - `View All Users`: For reading Users information.
    - In the "Security" section, Salesforce now requires some security controls for new apps; they
      are checked by default and cannot be unchecked:
        - Require Proof Key for Code Exchange (PKCE) extension for Supported Authorization Flows
        - Enable Refresh Token Rotation
        - Limit Idle Refresh Token Time-to-Live (TTL) to 30 Days

      Leave them as they are; they do not affect the proxy, as it does not use refresh tokens.
      ![Salesforce Application Security Settings](img/app_security_settings.png)

    After finishing this, this how your application should look like (OAuth scopes and flow
    enablement; see the "Security" section above for the current security settings):
    ![Salesforce Application Example](img/app_creation_settings.png)
2. Once created, edit the application.
    - In Policies tab, ensure "Enable Client Credentials Flow" is checked with the user assigned.
    ![Salesforce Application Policies Example](img/app_policies.png)
    - In Settings, `OAuth Settings` > `Security`, also check "Enforce Refresh Token IP Allowlist".
      Until it is checked, the app's OAuth security checks are not fully green in Salesforce. As the
      proxy never requests a refresh token, there is no need to add any IP address; just check it.
      Salesforce then asks you to "Confirm and Lock Security Controls": review the controls and click
      `Confirm`. After locking, only Salesforce Customer Support can change them.
    ![Salesforce Confirm and Lock Security Controls](img/app_security_controls_lock.png)
    - In Settings, go to `OAuth Settings` and click on `Consumer Key and Consumer Secret` link to get the values required for the next step.
    ![Salesforce Application Settings Example](img/app_settings.png)
3. Update the content of `PSOXY_SALESFORCE_CLIENT_ID` from Consumer Key and
   `PSOXY_SALESFORCE_CLIENT_SECRET` from Consumer Secret
4. Finally, we recommend to run `test-salesforce` script with all the queries in the example to ensure the expected information covered by rules can be obtained from Salesforce API. Some test calls may fail with a 400 (bad request) response. That is something expected if parameters requested on the query are not available (for example, running a SOQL query with fields that are NOT present in your model will force a 400 response from Salesforce API). If that is the case, a double check in the function logs can be done to ensure that this is the actual error happening, you should see an error like the following one:
```json
WARNING: Source API Error [{     "message": "\nLastModifiedById,NumberOfEmployees,OwnerId,Ownership,ParentId,Rating,Sic,Type\n                ^\nERROR at Row:1:Column:136\nNo such column 'Ownership' on entity 'Account'. If you are attempting to use a custom field, be sure to append the '__c' after the custom field name. Please reference your WSDL or the describe call for the appropriate names.",     "errorCode": "INVALID_FIELD"      }]
```
   In that case, removing from the query the fields `LastModifiedById,NumberOfEmployees,OwnerId, Ownership,ParentId,Rating,Sic,Type` will fix the issue`.

   However, if running any of the queries you receive a 401/403/500/512. A 401/403 it might be related to some misconfiguration in the Salesforce Application due lack of permissions; a 500/512 it could be related to missing parameter in the function configuration (for example, a missing value for `salesforce_domain` variable in your terraform vars)

## Migrating an existing Salesforce app

Apps created before Salesforce's new security requirements keep working, but they may not show
all OAuth security checks as green. To align an existing app with the steps above, without
creating a new one or changing the proxy configuration:

1. Edit the app and, in `OAuth Settings`, remove the scope Perform requests at any time
   (`refresh_token`, `offline_access`). The proxy does not use it.
2. In the `Security` section, check:
    - Require Proof Key for Code Exchange (PKCE) extension for Supported Authorization Flows
    - Enable Refresh Token Rotation
    - Limit Idle Refresh Token Time-to-Live (TTL) to 30 Days
    - Enforce Refresh Token IP Allowlist (no IP address is needed)
3. Save, then click `Confirm` in the "Confirm and Lock Security Controls" dialog.

The Consumer Key and Consumer Secret do not change, so `PSOXY_SALESFORCE_CLIENT_ID` and
`PSOXY_SALESFORCE_CLIENT_SECRET` do not need to be updated. Run `test-salesforce` afterwards to
confirm the connection still works.

NOTE: derived from [worklytics-connector-specs](../../../infra/modules/worklytics-connector-specs/main.tf); refer to that for definitive information.
