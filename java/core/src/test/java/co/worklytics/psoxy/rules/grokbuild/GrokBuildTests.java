package co.worklytics.psoxy.rules.grokbuild;

import co.worklytics.psoxy.rules.JavaRulesTestBaseCase;
import co.worklytics.psoxy.rules.RESTRules;
import lombok.Getter;
import org.junit.jupiter.api.Test;

import java.util.stream.Stream;

@Getter
public class GrokBuildTests extends JavaRulesTestBaseCase {

    final RESTRules rulesUnderTest = PrebuiltSanitizerRules.GROK_BUILD;

    final RulesTestSpec rulesTestSpec = RulesTestSpec.builder()
        .defaultScopeId("cursor")
        .sourceKind("cursor")
        .exampleApiResponsesDirectoryPath("example-api-responses/original/")
        .exampleSanitizedApiResponsesPath("example-api-responses/sanitized/")
        .checkUncompressedSSMLength(false)
        .build();

    @Override
    public Stream<InvocationExample> getExamples() {
        return Stream.of(
            // Daily Usage Data endpoint (POST)
            InvocationExample.of("https://api.cursor.com/teams/daily-usage-data", "daily-usage-data.json", "POST"),

            // Filtered Usage Events endpoint (POST)
            InvocationExample.of("https://api.cursor.com/teams/filtered-usage-events", "filtered-usage-events.json", "POST"),

            // Team Members endpoint (GET)
            InvocationExample.of("https://api.cursor.com/teams/members", "team-members.json")
        );
    }

    @Test
    public void filteredUsageEvents_pseudonymizesProjectName() {
        String sanitized = sanitize("POST", "https://api.cursor.com/teams/filtered-usage-events", asJson("filtered-usage-events.json"));

        assertPseudonymized(sanitized, "widgets-backend");
        assertNotSanitized(sanitized, "proj_abc123");
    }
}

