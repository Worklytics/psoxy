package co.worklytics.psoxy.rules.msft;

import co.worklytics.psoxy.rules.Rules2;
import co.worklytics.psoxy.rules.JavaRulesTestBaseCase;
import lombok.Getter;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.util.Arrays;
import java.util.Collection;
import java.util.stream.Stream;

public class EntraIDTests extends JavaRulesTestBaseCase {

    @Getter
    final Rules2 rulesUnderTest = PrebuiltSanitizerRules.ENTRA_ID;

    @Getter
    final RulesTestSpec rulesTestSpec = RulesTestSpec.builder()
            .sourceFamily("microsoft-365")
            .defaultScopeId("azure-ad")
            .sourceKind("entra-id")
            .build();

    // for cases where 'rulesTestSpec' will be overridden (Calendar)
    public static final String ENTRA_ID_API_EXAMPLES_PATH = "sources/microsoft-365/entra-id/example-api-responses/original/";

    @Test
    void user() {
        String jsonString = asJson(ENTRA_ID_API_EXAMPLES_PATH, "user.json");

        String endpoint = "https://graph.microsoft.com/v1.0/users/p~2343adsfasdfa";

        Collection<String> PII = Arrays.asList(
                "MeganB@M365x214355.onmicrosoft.com",
                "Megan",
                "Bowen",
                "Megan Bowen",
                "+1 412 555 0109"
        );
        assertNotSanitized(jsonString, PII);

        String sanitized = this.sanitize(endpoint, jsonString);

        assertPseudonymized(sanitized, "MeganB@M365x214355.onmicrosoft.com");
        assertPseudonymized(sanitized, "megan@M365x214355.onmicrosoft.com"); //her alias
        assertRedacted(sanitized,
                "Megan",
                "Bowen",
                "Megan Bowen",
                "+1 412 555 0109"
        );

        assertUrlWithSubResourcesBlocked(endpoint);
    }

    @Test
    void users() {
        String jsonString = asJson(ENTRA_ID_API_EXAMPLES_PATH, "users.json");

        String endpoint = "https://graph.microsoft.com/v1.0/users";

        Collection<String> PII = Arrays.asList(
                "john@worklytics.onmicrosoft.com",
                "Paul Allen",
                "no-mail-example@worklytics.onmicrosoft.com"
        );
        assertNotSanitized(jsonString, PII);

        String sanitized = this.sanitize(endpoint, jsonString);

        assertPseudonymized(sanitized, "john@worklytics.onmicrosoft.com");
        // "no-mail-example@worklytics.onmicrosoft.com" is that user's userPrincipalName (they have
        // no mail); userPrincipalName isn't a modeled GraphUser field, so it's dropped entirely
        // by the schema (not merely redacted-in-place).
        assertRedacted(sanitized, "no-mail-example@worklytics.onmicrosoft.com", "Paul Allen");
    }


    // case that ACTUALLY looks like what we call ...
    @ValueSource(strings = {
            "https://graph.microsoft.com/v1.0/users?$select=preferredLanguage,isResourceAccount,mail,city,displayName,givenName,jobTitle,employeeId,accountEnabled,otherMails,businessPhones,mobilePhone,officeLocation,surname,id,state,usageLocation,userType,department&$top=50",
            "https://graph.microsoft.com/v1.0/users?$select=preferredLanguage,isResourceAccount,mail,city,displayName,givenName,jobTitle,employeeId,accountEnabled,otherMails,businessPhones,mobilePhone,officeLocation,surname,id,state,usageLocation,userType,department&$top=50&$skiptoken=234234",
    })
    @ParameterizedTest
    void users_select(String endpoint) {
        String jsonString = asJson(ENTRA_ID_API_EXAMPLES_PATH, "users.json");

        Collection<String> PII = Arrays.asList(
                "john@worklytics.onmicrosoft.com",
                "Paul Allen"
        );
        assertNotSanitized(jsonString, PII);

        String sanitized = this.sanitize(endpoint, jsonString);

        assertPseudonymized(sanitized, "john@worklytics.onmicrosoft.com");
        assertRedacted(sanitized, "Paul Allen");
    }


    @Test
    void users_filter() {
        String jsonString = asJson(ENTRA_ID_API_EXAMPLES_PATH, "users.json");

        // $filter, as used to partition user enumeration across parallel jobs by userPrincipalName prefix
        String endpoint = "https://graph.microsoft.com/v1.0/users?$filter=startswith(userPrincipalName,'a')";

        Collection<String> PII = Arrays.asList(
                "john@worklytics.onmicrosoft.com",
                "Paul Allen"
        );
        assertNotSanitized(jsonString, PII);

        String sanitized = this.sanitize(endpoint, jsonString);

        assertPseudonymized(sanitized, "john@worklytics.onmicrosoft.com");
        assertRedacted(sanitized, "Paul Allen");
    }

    @Test
    void group() {
        String endpoint = "https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315";
        assertUrlWithQueryParamsAllowed(endpoint);
    }

    @Test
    void groups() {
        String endpoint = "https://graph.microsoft.com/v1.0/groups";
        assertUrlWithQueryParamsAllowed(endpoint);
    }

    @Test
    void groupMembers() {
        String endpoint = "https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315/members?$count=true";

        String jsonString = asJson(ENTRA_ID_API_EXAMPLES_PATH, "group-members.json");
        assertNotSanitized(jsonString,
                "Adele Vance",
                "AdeleV@M365x214355.onmicrosoft.com",
                "Vance",
                "+1 425 555 0109",
                "+1 502 555 0144",
                "Patti Fernandez",
                "PattiF@M365x214355.onmicrosoft.com"
        );

        String sanitized = this.sanitize(endpoint, jsonString);

        // GraphGroupMember only models "id"; name/mail/phone fields are dropped entirely
        // (not merely redacted-in-place).
        assertRedacted(sanitized,
                "Adele Vance",
                "AdeleV@M365x214355.onmicrosoft.com",
                "Vance",
                "+1 425 555 0109",
                "+1 502 555 0144",
                "Patti Fernandez",
                "PattiF@M365x214355.onmicrosoft.com"
        );
    }


    public Stream<InvocationExample> getExamples() {
        return Stream.of(
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315/members?$count=true", "group-members.json"),
                // groups/{id}/members - with all allowed query params
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315/members?$top=50&$select=id&$skiptoken=abcXYZ123&$orderBy=id&$count=true", "group-members.json"),
                // groups/{id}/members/{oDataType} - real shape sent by GroupMemberInput (oDataType path segment + $top=500&$select=id&$count=true)
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315/members/microsoft.graph.user?$top=500&$select=id&$count=true", "group-members.json"),
                InvocationExample.of("https://graph.microsoft.com/v1.0/users/12398123012312", "user.json"),
                // users/{id} - with all allowed query params
                InvocationExample.of("https://graph.microsoft.com/v1.0/users/12398123012312?$select=id,mail", "user.json"),
                InvocationExample.of("https://graph.microsoft.com/v1.0/users", "users.json"),
                // users - with all allowed query params
                InvocationExample.of("https://graph.microsoft.com/v1.0/users?$top=50&$select=id,mail&$skiptoken=abcXYZ123&$orderBy=id&$count=true&$filter=startswith(userPrincipalName,'a')", "users.json"),
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315", "group.json"),
                // groups/{id} - allowedQueryParams is "*" (unrestricted); proves an arbitrary/unlisted param is still allowed
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups/02bd9fd6-8f93-4758-87c3-1fb73740a315?arbitraryTestParam=shouldBeAllowed", "group.json"),
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups", "groups.json"),
                // groups - allowedQueryParams is "*" (unrestricted); proves an arbitrary/unlisted param is still allowed
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups?arbitraryTestParam=shouldBeAllowed", "groups.json"),
                // groups - real shape sent by AzureADGroupInput ($select=id,mail,displayName&$top=<pageSize>)
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups?$select=id,mail,displayName&$top=100", "groups.json"),
                // groups pagination - real shape of a page-2 request following @odata.nextLink (no captured
                // fixture has a real nextLink for this endpoint; $skiptoken is the documented MSFT Graph
                // continuation param, combined with the same $select/$top shape as the first page above)
                InvocationExample.of("https://graph.microsoft.com/v1.0/groups?$select=id,mail,displayName&$top=100&$skiptoken=abcXYZ123", "groups.json"),
                // mailboxSettings with a custom time zone and scheduled auto-replies
                InvocationExample.of("https://graph.microsoft.com/v1.0/users/12398123012312?$select=id,mail,mailboxSettings", "user_mailboxSettings.json"),
                // users page with an @odata.nextLink
                InvocationExample.of("https://graph.microsoft.com/v1.0/users?$top=100&$select=id,mail,otherMails,proxyAddresses,employeeId,accountEnabled", "users_paginated.json"),
                // continuation request following that @odata.nextLink
                InvocationExample.of("https://graph.microsoft.com/v1.0/users?$top=100&$select=id,mail,otherMails,proxyAddresses,employeeId,accountEnabled&$skiptoken=RFNwdAIAAQAAABc6QWRlbGVWQE0zNjV4MjE0MzU1Lm9ubWljcm9zb2Z0LmNvbSlVc2VyXzg3ZDM0OWVkLTQ0ZDctNDNlMS05YTgzLTVmMjQwNmRlZTViZLkAAAAAAAAAAAAA", "users.json"),
                // users page whose @odata.nextLink uses URL-encoded query keys (%24skiptoken)
                InvocationExample.of("https://graph.microsoft.com/v1.0/users?$top=100&$select=id,mail,otherMails,proxyAddresses,employeeId,accountEnabled", "users_paginated_encoded.json")
        );
    }
}