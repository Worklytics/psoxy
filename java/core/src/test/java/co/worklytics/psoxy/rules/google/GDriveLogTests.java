package co.worklytics.psoxy.rules.google;

import co.worklytics.psoxy.rules.JavaRulesTestBaseCase;
import co.worklytics.psoxy.rules.RESTRules;
import co.worklytics.psoxy.rules.Rules2;
import com.avaulta.gateway.rules.transforms.HashIp;
import lombok.Getter;
import lombok.SneakyThrows;
import org.junit.jupiter.api.Test;

import java.net.URL;
import java.util.Arrays;
import java.util.Collection;
import java.util.stream.Stream;

class GDriveLogTests extends JavaRulesTestBaseCase {

    @SneakyThrows
    public RESTRules getRulesUnderTest() {
        return yamlMapper.readValue(
            this.getClass().getClassLoader().getResourceAsStream("sources/google-workspace/gdrive-log/gdrive-log.yaml"),
            Rules2.class
        );
    }

    @Getter
    final RulesTestSpec rulesTestSpec = RulesTestSpec.builder()
        .sourceFamily("google-workspace")
        .defaultScopeId("gapps")
        .sourceKind("gdrive-log")
        .build();

    @SneakyThrows
    @Test
    void activities() {
        String endpoint = "https://admin.googleapis.com/admin/reports/v1/activity/users/all/applications/drive";
        String jsonString = asJson("drive-activities.json");

        Collection<String> PII = Arrays.asList(
            "alice@acme.com",
            "mary@acme.com",
            "bob@acme.com",
            "neil@acme.com"
        );
        assertNotSanitized(jsonString, PII);
        assertNotSanitized(jsonString, "203.0.113.47", "198.51.100.23");

        String sanitized =
            sanitizer.sanitize("GET", new URL(endpoint), jsonString);

        assertPseudonymized(sanitized, PII);
        assertTransformed(sanitized, Arrays.asList("203.0.113.47", "198.51.100.23"), HashIp.builder().build());
        assertPseudonymized(sanitized,
            "114928375610284756193",
            "109384756102938475610",
            "118472930184756201847",
            "105738294017384756201"
        );

        assertNotSanitized(jsonString,
            "Meeting notes",
            "Shared with Finance",
            "Q3 planning spreadsheet",
            "Customer list.csv",
            "FY26 compensation model",
            "Draft - compensation",
            "Copy of Meeting notes",
            "Personal drafts",
            "salary review 2024",
            "Confidential",
            "Owning team",
            "4242424242.pdf"
        );
        assertRedacted(sanitized,
            "Meeting notes",
            "Shared with Finance",
            "Q3 planning spreadsheet",
            "Customer list.csv",
            "FY26 compensation model",
            "Draft - compensation",
            "Copy of Meeting notes",
            "Personal drafts",
            "salary review 2024",
            "Confidential",
            "Owning team",
            "4242424242.pdf"
        );

        assertUrlWithQueryParamsAllowed(endpoint);
        assertUrlBlocked("https://admin.googleapis.com/admin/reports/v1/activity/users/all/applications/meet");
        assertUrlBlocked("https://admin.googleapis.com/admin/reports/v1/activity/users/all/applications/chat");
        assertUrlBlocked("https://www.googleapis.com/drive/v3/files");
    }

    @SneakyThrows
    @Test
    void parameterAllowListIsAnchored() {
        String endpoint = "https://admin.googleapis.com/admin/reports/v1/activity/users/all/applications/drive";
        // names that merely contain an allowed parameter name (doc_id, target_user, ...) must still be redacted
        String jsonString = "{\"items\":[{\"events\":[{\"name\":\"view\",\"parameters\":["
            + "{\"name\":\"doc_id\",\"value\":\"allowed-doc-id\"},"
            + "{\"name\":\"doc_id_label\",\"value\":\"secret-label\"},"
            + "{\"name\":\"target_user_name\",\"value\":\"secret-name\"}"
            + "]}]}]}";

        String sanitized = sanitizer.sanitize("GET", new URL(endpoint), jsonString);

        assertNotSanitized(sanitized, "allowed-doc-id");
        assertRedacted(sanitized, "secret-label", "secret-name");
    }

    @SneakyThrows
    @Test
    void file() {
        String endpoint = "https://www.googleapis.com/drive/v3/files/1DWuYM3ot_sAyEQqOz0xWJ9bVMSYzOmRNeBqbgtSwuK8";
        String jsonString = asJson("file.json");

        assertNotSanitized(jsonString, "alice@acme.com");
        assertNotSanitized(jsonString, "Q3 Planning Doc", "internal planning notes", "Alice Example", "anyoneWithLink");

        String sanitized = sanitizer.sanitize("GET", new URL(endpoint), jsonString);

        assertPseudonymized(sanitized, "alice@acme.com");
        assertRedacted(sanitized, "Q3 Planning Doc", "internal planning notes", "Alice Example", "anyoneWithLink");
        // fields outside the response schema (custom metadata, photo GPS) are dropped
        assertNotSanitized(jsonString, "carol@acme.com", "dave@acme.com", "37.4219983");
        assertRedacted(sanitized, "carol@acme.com", "dave@acme.com", "37.4219983", "appProperties", "imageMediaMetadata");
        // containment needed to build file -> folder -> shared drive hierarchy
        assertNotSanitized(sanitized, "0BfolderParentIdxyz", "0ANsharedDriveId", "application/vnd.google-apps.document");

        assertUrlAllowed(endpoint + "?supportsAllDrives=true&fields=id,mimeType,parents,driveId,owners");
        assertUrlWithQueryParamsBlocked(endpoint);
        assertUrlBlocked("https://www.googleapis.com/drive/v3/files/1DWuYM3ot_sAyEQqOz0xWJ9bVMSYzOmRNeBqbgtSwuK8/revisions");
        assertUrlBlocked("https://www.googleapis.com/drive/v3/files/1DWuYM3ot_sAyEQqOz0xWJ9bVMSYzOmRNeBqbgtSwuK8/permissions");
        assertUrlBlocked("https://www.googleapis.com/drive/v3/files/1DWuYM3ot_sAyEQqOz0xWJ9bVMSYzOmRNeBqbgtSwuK8/comments");
    }

    @SneakyThrows
    @Test
    void drive() {
        String endpoint = "https://www.googleapis.com/drive/v3/drives/0ANsharedDriveId";
        String jsonString = asJson("drive.json");

        assertNotSanitized(jsonString, "Engineering Shared Drive");

        String sanitized = sanitizer.sanitize("GET", new URL(endpoint), jsonString);

        assertRedacted(sanitized, "Engineering Shared Drive");
        assertNotSanitized(sanitized, "0ANsharedDriveId");

        assertUrlAllowed(endpoint + "?fields=id,name");
        assertUrlWithQueryParamsBlocked(endpoint);
        assertUrlBlocked("https://www.googleapis.com/drive/v3/drives");
    }

    @Override
    public Stream<InvocationExample> getExamples() {
        return Stream.of(
            InvocationExample.of("https://admin.googleapis.com/admin/reports/v1/activity/users/all/applications/drive", "drive-activities.json"),
            InvocationExample.of("https://www.googleapis.com/drive/v3/files/1DWuYM3ot_sAyEQqOz0xWJ9bVMSYzOmRNeBqbgtSwuK8", "file.json"),
            InvocationExample.of("https://www.googleapis.com/drive/v3/files/0BfolderParentIdxyz", "folder.json"),
            InvocationExample.of("https://www.googleapis.com/drive/v3/drives/0ANsharedDriveId", "drive.json")
        );
    }
}
