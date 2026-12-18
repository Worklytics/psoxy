package co.worklytics.psoxy.rules.google;

import co.worklytics.psoxy.rules.JavaRulesTestBaseCase;
import co.worklytics.psoxy.rules.RESTRules;

import java.util.stream.Stream;

public class GeminiInWorkspaceApps_NoAppIdsTests extends JavaRulesTestBaseCase {

    @Override
    public RESTRules getRulesUnderTest() {
        return PrebuiltSanitizerRules.GEMINI_IN_WORKSPACE_APPS_NO_APP_IDS;
    }

    @Override
    public RulesTestSpec getRulesTestSpec() {
        return RulesTestSpec.builder()
            .sourceFamily("google-workspace")
            .defaultScopeId("gapps")
            .sourceKind("gemini-in-workspace-apps")
            .rulesFile("gemini-in-workspace-apps_no-app-ids")
            .exampleSanitizedApiResponsesPath("example-api-responses/sanitized_no-app-ids/")
            .build();
    }

    @Override
    public Stream<InvocationExample> getExamples() {
        return Stream.of(
            InvocationExample.of("https://admin.googleapis.com/admin/reports/v1/activity/users/all/applications/gemini_in_workspace_apps", "admin_reports_v1_activity_users_{userKey}_applications_gemini_in_workspace_apps.json")
        );
    }
}
