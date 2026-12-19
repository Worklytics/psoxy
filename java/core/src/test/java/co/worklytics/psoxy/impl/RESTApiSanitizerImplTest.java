package co.worklytics.psoxy.impl;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import java.net.URL;
import java.time.Duration;
import java.util.Arrays;
import java.util.Base64;
import java.util.Collection;
import java.util.Iterator;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.regex.Pattern;
import javax.inject.Inject;
import javax.inject.Singleton;
import org.apache.commons.lang3.StringUtils;
import org.apache.commons.lang3.tuple.Pair;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;
import com.avaulta.gateway.pseudonyms.Pseudonym;
import com.avaulta.gateway.pseudonyms.PseudonymEncoder;
import com.avaulta.gateway.pseudonyms.PseudonymImplementation;
import com.avaulta.gateway.pseudonyms.impl.UrlSafeTokenPseudonymEncoder;
import com.avaulta.gateway.rules.Endpoint;
import com.avaulta.gateway.rules.JsonSchema;
import com.avaulta.gateway.rules.JsonSchemaFilter;
import com.avaulta.gateway.rules.ParameterSchema;
import com.avaulta.gateway.rules.RequestBodySchema;
import com.avaulta.gateway.rules.transforms.EncryptIp;
import com.avaulta.gateway.rules.transforms.HashIp;
import com.avaulta.gateway.rules.transforms.Transform;
import com.avaulta.gateway.tokens.ReversibleTokenizationStrategy;
import com.avaulta.gateway.tokens.impl.Sha256DeterministicTokenizationStrategy;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.jayway.jsonpath.JsonPath;
import com.jayway.jsonpath.MapFunction;
import co.worklytics.psoxy.ConfigRulesModule;
import co.worklytics.psoxy.Pseudonymizer;
import co.worklytics.psoxy.PseudonymizerImplFactory;
import co.worklytics.psoxy.PsoxyModule;
import co.worklytics.psoxy.RESTApiSanitizerFactory;
import co.worklytics.psoxy.gateway.ApiModeConfig;
import co.worklytics.psoxy.gateway.ConfigService;
import co.worklytics.psoxy.gateway.ProxyConfigProperty;
import co.worklytics.psoxy.gateway.SecretStore;
import co.worklytics.psoxy.rules.PrebuiltSanitizerRules;
import co.worklytics.psoxy.rules.Rules2;
import co.worklytics.test.MockModules;
import co.worklytics.test.TestModules;
import co.worklytics.test.TestUtils;
import dagger.Component;
import dagger.Module;
import dagger.Provides;
import lombok.SneakyThrows;

class RESTApiSanitizerImplTest {


    RESTApiSanitizerImpl sanitizer;

    @Inject
    protected RESTApiSanitizerFactory sanitizerFactory;

    @Inject
    protected ReversibleTokenizationStrategy reversibleTokenizationStrategy;

    @Inject
    protected UrlSafeTokenPseudonymEncoder pseudonymEncoder;

    @Inject
    protected PseudonymizerImplFactory pseudonymizerImplFactory;

    @Inject
    ConfigService config;
    @Inject
    ApiModeConfig apiModeConfig;
    @Inject
    SecretStore secretStore;


    @Singleton
    @Component(
            modules = {
                PsoxyModule.class,
                TestModules.ForGenMetadataConfig.class,
        TestModules.ForSystemClock.class,
        MockModules.ForOpenNlp.class,
                TestModules.ForApiModeConfig.class,
                MockModules.ForHostEnvironment.class,
                ForConfigService.class,
                MockModules.ForSecretStore.class,
            // TestModules.ForSecretStore.class,
            })
    public interface Container {
        void inject(RESTApiSanitizerImplTest test);
    }

    @Module
    public interface ForConfigService {
        @Provides
        @Singleton
        static ConfigService configService() {
            ConfigService mock = MockModules.provideMock(ConfigService.class);
            when(mock.getConfigPropertyOrError(eq(ProxyConfigProperty.SOURCE))).thenReturn("gmail");

            return mock;
        }
    }

    @BeforeEach
    public void setup() {
        Container container = DaggerRESTApiSanitizerImplTest_Container.create();
        container.inject(this);

        when(apiModeConfig.getTargetHost()).thenReturn(Optional.of("gmail.googleapis.com"));
        when(apiModeConfig.getRequestPathPrefixToTrim()).thenReturn(Optional.empty());

        Pseudonymizer pseudonymizer = pseudonymizerImplFactory
                .create(Pseudonymizer.ConfigurationOptions.builder().build());

        sanitizer = sanitizerFactory.create(PrebuiltSanitizerRules.DEFAULTS.get("gmail"),
                pseudonymizer);
        sanitizer.setSanitizationTimeout(Duration.ofSeconds(5));
    }

    @SneakyThrows
    @Test
    void sanitize_poc() {

        String jsonPart = "{\n" + "        \"name\": \"To\",\n"
                + "        \"value\": \"ops@worklytics.co\"\n" + "      }";

        String jsonString = new String(TestUtils.getData(
                "sources/google-workspace/gmail/example-api-responses/original/message.json"));

        // verify precondition that example actually contains something we need to pseudonymize
        assertTrue(jsonString.contains(jsonPart));
        assertTrue(jsonString.contains("alice@worklytics.co"));
        assertTrue(jsonString.contains("Subject"));

        String sanitized = sanitizer.sanitize("GET",
                new URL("https", "gmail.googleapis.com",
                        "/gmail/v1/users/me/messages/17c3b1911726ef3f\\?format=metadata"),
                jsonString);


        // email address should disappear
        assertFalse(sanitized.contains(jsonPart));
        assertFalse(sanitized.contains(jsonPart.replaceAll("\\s", "")));
        assertFalse(sanitized.contains("alice@worklytics.co"));

        // redaction should remove 'Subject' header entirely; and NOT just replace it with `null`
        assertFalse(sanitized.contains("Subject"));
        assertFalse(sanitized.contains("null"));
    }

    @SneakyThrows
    @Test
    void sanitize_ndjson() {

        String jsonPart = "{\n" + "        \"name\": \"To\",\n"
                + "        \"value\": \"ops@worklytics.co\"\n" + "      }";

        String jsonString = new String(TestUtils.getData(
                "sources/google-workspace/gmail/example-api-responses/original/message.json"));

        // verify precondition that example actually contains something we need to pseudonymize
        assertTrue(jsonString.contains(jsonPart));
        assertTrue(jsonString.contains("alice@worklytics.co"));
        assertTrue(jsonString.contains("Subject"));


        // convert to canonical json, double it
        jsonString = jsonString.replaceAll("\\s", "");
        jsonString = jsonString + "\n" + jsonString;

        String sanitized = sanitizer.sanitize("GET",
                new URL("https", "gmail.googleapis.com",
                        "/gmail/v1/users/me/messages/17c3b1911726ef3f\\?format=metadata"),
                jsonString);

        // email address should disappear
        assertFalse(sanitized.contains(jsonPart));
        assertFalse(sanitized.contains(jsonPart.replaceAll("\\s", "")));
        assertFalse(sanitized.contains("alice@worklytics.co"));

        // redaction should remove 'Subject' header entirely; and NOT just replace it with `null`
        assertFalse(sanitized.contains("Subject"));
        assertFalse(sanitized.contains("null"));

        // test that two lines of ndjson output, match two rows of expected output
        String expected = new String(TestUtils.getData(
                "sources/google-workspace/gmail/example-api-responses/sanitized/message.json"));
        expected = expected.replaceAll("\\s", "");
        expected = expected + "\n" + expected;
        assertEquals(expected, sanitized);
    }



    @SneakyThrows
    @ValueSource(strings = {
            "https://gmail.googleapis.com/gmail/v1/users/me/messages/17c3b1911726ef3f?format=metadata",
            "https://gmail.googleapis.com/gmail/v1/users/me/messages",})
    @ParameterizedTest
    void allowedEndpointRegex_allowed(String url) {
        assertTrue(sanitizer.isAllowed("GET", new URL(url)));
    }

    @SneakyThrows
    @ValueSource(strings = {"https://gmail.googleapis.com/gmail/v1/users/me/threads",
            "https://gmail.googleapis.com/gmail/v1/users/me/profile",
            "https://gmail.googleapis.com/gmail/v1/users/me/settings/forwardingAddresses",
            "https://gmail.googleapis.com/gmail/v1/users/me/somethingPrivate/17c3b1911726ef3f\\?attemptToTrickRegex=messages",
            "https://gmail.googleapis.com/gmail/v1/users/me/should-not-pass?anotherAttempt=https://gmail.googleapis.com/gmail/v1/users/me/messages"})
    @ParameterizedTest
    void allowedEndpointRegex_blocked(String url) {
        assertFalse(sanitizer.isAllowed("GET", new URL(url)));
    }




    @SneakyThrows
    @ValueSource(strings = {"\"https://asdf.google.com/asdf/?asdf=2134&Pwd=1234asAf&\"", // url as
                                                                                         // JSON
                                                                                         // string
            "\"J8H8eavweUcd321==\"", // base64-encoded value as a JSON-string
            "{\"uuid\":\"J8H8eavweUcd321==\",\"start_time\":\"2019-08-16T19:00:00Z\"}", // JSON
                                                                                        // object
                                                                                        // with
                                                                                        // nested
                                                                                        // URL
                                                                                        // encoded
    })
    @ParameterizedTest
    void preservesRoundTrip(String value) {
        Object document = sanitizer.getJsonConfiguration().jsonProvider().parse(value);
        assertEquals(value, sanitizer.getJsonConfiguration().jsonProvider().toJson(document),
                "value not preserved roundtrip");

        // matches default JSON serialization
        assertEquals(value, ((new ObjectMapper()).writer().writeValueAsString(document)));
    }

    @SneakyThrows
    @ValueSource(
            strings = {"{\"uuid\":\"J8H8eavweUcd321==\",\"start_time\":\"2019-08-16T19:00:00Z\"}", // JSON
                                                                                                   // object
                                                                                                   // with
                                                                                                   // nested
                                                                                                   // URL
                                                                                                   // encoded
                    "[{\"uuid\":\"J8H8eavweUcd321==\",\"start_time\":\"2019-08-16T19:00:00Z\"}]", // JSON
                                                                                                  // object
                                                                                                  // with
                                                                                                  // nested
                                                                                                  // URL
                                                                                                  // encoded
            })
    @ParameterizedTest
    void preservesRoundTrip_afterNoop(String value) {
        Object document = sanitizer.getJsonConfiguration().jsonProvider().parse(value);

        JsonPath.compile("$..uuid").map(document, (i, c) -> i, sanitizer.getJsonConfiguration());

        assertEquals(value, sanitizer.getJsonConfiguration().jsonProvider().toJson(document),
                "value not preserved roundtrip");

        // matches default JSON serialization
        assertEquals(value, ((new ObjectMapper()).writer().writeValueAsString(document)));
    }



    @Test
    void tokenize_regex() {
        String path =
                "/v1.0/$metadata#users('48d31887-5fad-4d73-a9f5-3c356e68a038')/calendars('AAMkAGVmMDEzMTM4LTZmYWUtNDdkNC1hMDZiLTU1OGY5OTZhYmY4OABGAAAAAAAiQ8W967B7TKBjgx9rVEURBwAiIsqMbYjsT5e-T7KzowPTAAAAAAEGAAAiIsqMbYjsT5e-T7KzowPTAAABuC35AAA%3D')/events";
        String host = "https://graph.microsoft.com";
        MapFunction f = sanitizer.sanitizerUtils.getTokenize(Transform.Tokenize.builder()
                .includeEncrypted(true)
                .regex("^https://graph.microsoft.com/v1.0/(.*)$").build());
        String r = (String) f.map(host + path, sanitizer.getJsonConfiguration());


        assertNotEquals(host + path, r);
        assertEquals(host + path, pseudonymEncoder.decodeAndReverseAllContainedKeyedPseudonyms(r,
                reversibleTokenizationStrategy));
    }


    @SneakyThrows
    @ValueSource(strings = {"GET", "POST", "PUT", "PATCH"})
    @ParameterizedTest
    void allHttpMethodsAllowed(String httpMethod) {
        final URL EXAMPLE_URL = new URL("https://gmail.googleapis.com/gmail/v1/users/me/messages");
        assertTrue(sanitizer.isAllowed(httpMethod, EXAMPLE_URL));
    }

    @SneakyThrows
    @ValueSource(strings = {"POST", "PUT", "PATCH", "DELETE"})
    @ParameterizedTest
    void httpMethods_onlyGetAllowed(String notGet) {
        final URL EXAMPLE_URL = new URL("https://gmail.googleapis.com/gmail/v1/users/me/messages");
        RESTApiSanitizerImpl strictSanitizer = sanitizerFactory.create(Rules2.builder()
                .endpoint(Endpoint.builder().allowedMethods(Collections.singleton("GET"))
                        .pathRegex("^/gmail/v1/users/[^/]*/messages[/]?.*?$").build())
                .build(), sanitizer.pseudonymizer);

        assertTrue(strictSanitizer.isAllowed("GET", EXAMPLE_URL));
        assertFalse(strictSanitizer.isAllowed(notGet, EXAMPLE_URL));
    }

    @SneakyThrows
    @CsvSource(value = {
            "application/json; charset=utf-8",
            "Application/JSON; Charset=UTF-8",
    })
    @ParameterizedTest
    void requestBodySchema_matchesParameterizedJsonContentType(String contentType) {
        JsonSchema bodySchema = JsonSchema.builder()
                .type("object")
                .required(List.of("operation"))
                .properties(Map.of("operation", JsonSchema.builder().type("string").build()))
                .additionalProperties(false)
                .build();

        RESTApiSanitizerImpl strictSanitizer = sanitizerFactory.create(Rules2.builder()
                .endpoint(Endpoint.builder()
                        .allowedMethods(Set.of("POST"))
                        .pathTemplate("/api/v1/search")
                        .requestBody(RequestBodySchema.builder()
                                .content(Map.of("application/json", bodySchema))
                                .build())
                        .build())
                .build(), sanitizer.pseudonymizer);
        URL url = new URL("https://api.example.com/api/v1/search");

        assertFalse(strictSanitizer.isAllowed("POST", url, contentType, "{}"));
        assertTrue(strictSanitizer.isAllowed("POST", url, contentType,
                "{\"operation\":\"list\"}"));
    }

    @SneakyThrows
    @Test
    public void schema_poc() {
        String jsonString = new String(TestUtils.getData(
                "sources/google-workspace/gmail/example-api-responses/original/message.json"));


        final URL EXAMPLE_URL = new URL("https://gmail.googleapis.com/gmail/v1/users/me/messages/17c1f2e3a4b5c6d7");

        String sanitized = sanitizer.sanitize("GET", EXAMPLE_URL, jsonString);

        assertTrue(sanitized.contains("historyId"));

        JsonSchemaFilter jsonSchemaFilter = JsonSchemaFilter.builder().type("object")
                .properties(Map.<String, JsonSchemaFilter>of("id",
                        JsonSchemaFilter.builder().type("string").build(), "threadId",
                        JsonSchemaFilter.builder().type("string").build(), "labelIds",
                        JsonSchemaFilter.builder().type("array")
                                .items(JsonSchemaFilter.builder().type("string").build()).build(),
                        "payload",
                        JsonSchemaFilter.builder().type("object").properties(
                                Map.<String, JsonSchemaFilter>of("headers", JsonSchemaFilter
                                        .builder().type("array")
                                        .items(JsonSchemaFilter.builder().type("object")
                                                .properties(Map.<String, JsonSchemaFilter>of("name",
                                                        JsonSchemaFilter
                                                                .builder().type("string").build(),
                                                        "value",
                                                        JsonSchemaFilter.builder().type("string")
                                                                .build()))
                                                .build())
                                        .build(), "partId",
                                        JsonSchemaFilter.builder().type("string").build()))
                                .build(),
                        "sizeEstimate", JsonSchemaFilter.builder().type("integer").build(),
                        "internalDate", JsonSchemaFilter.builder().type("string").build()))
                .build();

        RESTApiSanitizerImpl strictSanitizer = sanitizerFactory.create(
                Rules2.builder()
                        .endpoint(Endpoint.builder().allowedMethods(Collections.singleton("GET"))
                                .pathRegex("^/gmail/v1/users/[^/]*/messages[/]?.*?$")
                                .responseSchema(jsonSchemaFilter).build())
                        .build(),
                sanitizer.pseudonymizer);

        String strict = strictSanitizer.sanitize("GET", EXAMPLE_URL, jsonString);

        assertTrue(strict.contains("internalDate"));
        assertFalse(strict.contains("historyId"));
    }




    @CsvSource(value = {
            // pseudonyms build with DEFAULT implementation always support URL_SAFE_TOKEN encoding
            "DEFAULT,test,false,URL_SAFE_TOKEN,t~Tt8H7clbL9y8ryN4_RLYrCEsKqbjJsWcPmKb4wOdZDI",
            "DEFAULT,test,true,URL_SAFE_TOKEN,p~Tt8H7clbL9y8ryN4_RLYrCEsKqbjJsWcPmKb4wOdZDKAHyevsJLhRTypmrf-DpBZ",
            "DEFAULT,alice@acme.com,true,URL_SAFE_TOKEN,p~UFdK0TvVTvZ23c6QslyCy0o2MSq2DRtDjEXfTPJyyMnKYUk8FJevl3wvFyZY0eF-@acme.com",
            "DEFAULT,alice@acme.com,false,URL_SAFE_TOKEN,t~UFdK0TvVTvZ23c6QslyCy0o2MSq2DRtDjEXfTPJyyMk@acme.com",
            "DEFAULT,alice@acme.com,true,URL_SAFE_HASH_ONLY,UFdK0TvVTvZ23c6QslyCy0o2MSq2DRtDjEXfTPJyyMk",
            "DEFAULT,alice@acme.com,false,URL_SAFE_HASH_ONLY,UFdK0TvVTvZ23c6QslyCy0o2MSq2DRtDjEXfTPJyyMk",
            // TODO: add an interesting case where base64 and base64-url encodings differ
            // "DEFAULT,blahBlahBlah,false,URL_SAFE_HASH_ONLY,UFdK0TvVTvZ23c6QslyCy0o2MSq2DRtDjEXfTPJyyMk",
    })
    @ParameterizedTest
    public void getPseudonymize_URL_SAFE_TOKEN(PseudonymImplementation implementation, String value,
            Boolean includeReversible, String encoding, String expected) {

        Pseudonymizer pseudonymizer =
                pseudonymizerImplFactory.create(Pseudonymizer.ConfigurationOptions.builder()
                        .pseudonymImplementation(implementation).build());

        sanitizer = sanitizerFactory.create(PrebuiltSanitizerRules.DEFAULTS.get("gmail"),
                pseudonymizer);

        String r = (String) sanitizer.sanitizerUtils
                .getPseudonymize(sanitizer.getPseudonymizer(), Transform.Pseudonymize.builder()
                        // includeOriginal must be 'false' for URL_SAFE_TOKEN
                        .includeReversible(includeReversible)
                        .encoding(PseudonymEncoder.Implementations.valueOf(encoding)).build())
                .map(value, sanitizer.getJsonConfiguration());

        assertEquals(expected, r);
    }

    @CsvSource(value = {"/,^/$", "/api/v1/users,^/api/v1/users$",
            "/api/v1/users/{id},^/api/v1/users/(?<id>[^/]+)$",
            "/api/v1/mail/{accountId}/messages/{id},^/api/v1/mail/(?<accountId>[^/]+)/messages/(?<id>[^/]+)$",
            "/enterprise.info,^/enterprise\\.info$",
            "/enterprise$something,^/enterprise\\$something$",
            "/enterprise-info,^/enterprise\\-info$", "/enterprise=info,^/enterprise\\=info$",
            "/enterprise+info,^/enterprise\\+info$", "/enterprise*info,^/enterprise\\*info$",})
    @ParameterizedTest
    void effectiveRegex_templates(String template, String expectedPattern) {
        String effectiveRegex =
                sanitizer.effectiveRegex(Endpoint.builder().pathTemplate(template).build());
        assertEquals(expectedPattern, effectiveRegex);
    }

    @CsvSource(value = {"GET,true", "POST,false", "PUT,false",})
    @ParameterizedTest
    void allowedHttpMethods(String method, Boolean allowed) {
        Endpoint endpoint = Endpoint.builder().allowedMethods(Collections.singleton("GET")).build();

        assertEquals(allowed, sanitizer.allowsHttpMethod(method).test(endpoint));
    }

    @SneakyThrows
    @CsvSource(value = {"https://api.example.com/api/v1/users/1,true",
            "https://api.example.com/api/v1/users,false",
            "https://api.example.com/api/v1/users/1?foo=bar,true",})
    @ParameterizedTest
    void hasPathTemplateMatchingUrl(String url, Boolean expected) {
        Endpoint endpoint = Endpoint.builder().pathTemplate("/api/v1/users/{id}").build();

        Map.Entry<Endpoint, Pattern> entry =
                Map.entry(endpoint, Pattern.compile(sanitizer.effectiveRegex(endpoint)));

        assertEquals(expected, sanitizer.getHasPathTemplateMatchingUrl(new URL(url)).test(entry));
    }

    @SneakyThrows
    @CsvSource(value = {"https://api.example.com/api/v1/users/1,true",
            "https://api.example.com/api/v1/users,false",
            "https://api.example.com/api/v1/users/1?foo=bar,true",
            "https://api.example.com/api/v1/users/1?FOO=bar,true",
            "https://api.example.com/api/v1/users/1?Foo=bar&BAR=baz,false",
            "https://api.example.com/api/v1/users/1?foo=bar&bar=foo,false",
            "https://api.example.com/api/v1/users/1?bar=foo,false",
            "https://api.example.com/api/v1/users/1?FOO=bar,true",
            "https://api.example.com/api/v1/users/1?Foo=bar,true",})
    @ParameterizedTest
    void hasPathTemplateMatchingUrl_queryParams(String url, Boolean expected) {
        Endpoint endpoint = Endpoint.builder().pathTemplate("/api/v1/users/{id}")
                .allowedQueryParams(List.of("foo")).build();

        Map.Entry<Endpoint, Pattern> entry =
                Map.entry(endpoint, Pattern.compile(sanitizer.effectiveRegex(endpoint)));

        assertEquals(expected, sanitizer.getHasPathTemplateMatchingUrl(new URL(url)).test(entry));
    }

    @CsvSource(value = {"foo,true", "FOO,true", "Foo,true", "bar,false",})
    @ParameterizedTest
    void allowedQueryParams_caseInsensitive(String queryParamName, Boolean expected) {
        Endpoint endpoint =
                Endpoint.builder().pathTemplate("/api/v1/users/{id}")
                        .allowedQueryParams(List.of("foo")).build();

        assertEquals(expected, sanitizer.allowedQueryParams(endpoint,
                List.of(Pair.of(queryParamName, "value"))));
    }

    @Test
    void allowedQueryParams_caseInsensitive_allowListAlsoMatchedCaseInsensitively() {
        Endpoint endpoint =
                Endpoint.builder().pathTemplate("/api/v1/users/{id}")
                        .allowedQueryParams(List.of("FOO")).build();

        assertTrue(sanitizer.allowedQueryParams(endpoint,
                List.of(Pair.of("foo", "value"))));
    }

    @SneakyThrows
    @Test
    void hasPathTemplateMatchingUrl_blocksSchemaKeysMissingFromTemplate() {
        Endpoint endpoint = Endpoint.builder()
                .pathTemplate("/api/v1/users/{id}")
                .pathParameterSchemas(Map.of("user", ParameterSchema.string()))
                .build();

        Map.Entry<Endpoint, Pattern> entry =
                Map.entry(endpoint, Pattern.compile(sanitizer.effectiveRegex(endpoint)));

        assertFalse(sanitizer.getHasPathTemplateMatchingUrl(
                new URL("https://api.example.com/api/v1/users/1")).test(entry));
    }


    @SneakyThrows
    @CsvSource(value = {"something",})
    @ParameterizedTest
    void pseudonymizeWithRegexMatches(String input) {

        Pseudonymizer pseudonymizer =
            pseudonymizerImplFactory.create(Pseudonymizer.ConfigurationOptions.builder()
                .pseudonymImplementation(PseudonymImplementation.DEFAULT).build());

        sanitizer = sanitizerFactory.create(PrebuiltSanitizerRules.DEFAULTS.get("gmail"),
            pseudonymizer);

        List<MapFunction> transforms = Arrays.asList(
            sanitizer.sanitizerUtils.getPseudonymizeRegexMatches(sanitizer.getPseudonymizer(),
                Transform.PseudonymizeRegexMatches.builder().regex(".*")
                    .includeReversible(true).build()),
            sanitizer.sanitizerUtils.getPseudonymizeRegexMatches(sanitizer.getPseudonymizer(),
                Transform.PseudonymizeRegexMatches.builder().regex(".*")
                    .includeReversible(false).build()),
            sanitizer.sanitizerUtils.getPseudonymize(sanitizer.getPseudonymizer(),
                Transform.Pseudonymize.builder().includeReversible(true)
                    .encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN).build()),
            sanitizer.sanitizerUtils.getPseudonymize(sanitizer.getPseudonymizer(),
                Transform.Pseudonymize.builder().includeReversible(false)
                    .encoding(PseudonymEncoder.Implementations.URL_SAFE_TOKEN)
                    .build()));

        List<String> pseudonymized = transforms.stream()
            .map(f -> (String) f.map(input, sanitizer.getJsonConfiguration()))
            .toList();

        UrlSafeTokenPseudonymEncoder encoder = new UrlSafeTokenPseudonymEncoder();

        List<Pseudonym> pseudonyms = pseudonymized.stream().map(s -> {
            try {
                return encoder.decode(s);
            } catch (Exception e) {
                return encoder.decode(StringUtils.replaceChars(s, ".+/", "--_"));
            }
        }).toList();

        List<String> hashes = pseudonyms.stream().map(Pseudonym::getHash)
            .map(Base64.getEncoder()::encode).map(String::new).toList();

        assertTrue(hashes.stream().allMatch(p -> Objects.equals(hashes.get(0), p)));
    }

    @CsvSource(value = {
        // original cases - must still pass
        "something,.*,t~EN_O0yRLJp7bRnw6HrbdPMLul_uqairwpevQ08HtEn0",
        "something,blah:.*thing,",                                                              // no match → redact
        "blah:something,blah:.*thing,t~ltpmWUv-gqwJTPjfusJMo8Cd45xhqDRQx6REW-gS2CU",
        "blah:something,blah:(.*),blah:t~EN_O0yRLJp7bRnw6HrbdPMLul_uqairwpevQ08HtEn0",

        // single @mention - pseudonymize username, preserve surrounding text
        "assigned to @alice,@([\\w.-]+),assigned to @t~3YAoyBkqpKrO4rk5ISA0dZSABykOBC7pEMmkL1L0HK4",
        "requested review from @bob,@([\\w.-]+),requested review from @t~kbEeZaASjfdRzw5DsaEMq4HoESgOdgoKQN3np2Gm_hY",

        // multiple @mentions - both pseudonymized independently, surrounding text preserved
        "assigned to @alice and unassigned @bob,@([\\w.-]+),assigned to @t~3YAoyBkqpKrO4rk5ISA0dZSABykOBC7pEMmkL1L0HK4 and unassigned @t~kbEeZaASjfdRzw5DsaEMq4HoESgOdgoKQN3np2Gm_hY",
        "requested review from @alice and removed review request for @bob,@([\\w.-]+),requested review from @t~3YAoyBkqpKrO4rk5ISA0dZSABykOBC7pEMmkL1L0HK4 and removed review request for @t~kbEeZaASjfdRzw5DsaEMq4HoESgOdgoKQN3np2Gm_hY",

        // same username twice - pseudonymized consistently
        "assigned to @alice and unassigned @alice,@([\\w.-]+),assigned to @t~3YAoyBkqpKrO4rk5ISA0dZSABykOBC7pEMmkL1L0HK4 and unassigned @t~3YAoyBkqpKrO4rk5ISA0dZSABykOBC7pEMmkL1L0HK4",

        // whitespace-only capture group - should be skipped, no real match → redact
        "assigned to @alice,(\\s+),",

        // blank input - no match → redact
        "   ,@([\\w.-]+),",
        ",@([\\w.-]+),",

        // group(1) text repeated inside group(0) - only exact group(1) span replaced, not all occurrences
        // pattern: @(alice) where group(0)=@alice, group(1)=alice
        // 'alice' also appears in surrounding text - only the @alice mention should be pseudonymized
        "alice requested review from @alice,@([\\w.-]+),alice requested review from @t~3YAoyBkqpKrO4rk5ISA0dZSABykOBC7pEMmkL1L0HK4",
    })
    @ParameterizedTest
    public void pseudonymizeWithRegexMatches_nonMatchingRedacted(String input, String regex,
                                                                 String expected) {
        MapFunction transform = sanitizer.sanitizerUtils.getPseudonymizeRegexMatches(
            sanitizer.getPseudonymizer(), Transform.PseudonymizeRegexMatches.builder()
                .regex(regex).includeReversible(false).build());

        assertEquals(StringUtils.trimToNull(expected),
            transform.map(input, sanitizer.getJsonConfiguration()));
    }

    @CsvSource(value = {"123.234.252.12,t~7USliSM4GiS0Xfk1DXIAH-4nK-UkLJlSAA_5ZqQh_CI",
            "10.0.0.1,t~3BU4goNN07w3ofq8v5ig2enxSWj9xnAnPOThel4mHTk",
            // some IPv6 cases
            "2001:0db8::1,t~njBikXo6n6-7z6JEg8zs_E89aJQ0lje1vW3O9EkS__8", // compressed zeros
            "2001:db8:0:0:0:0:2:1,t~I8-OlnbGQkV5ClnMrM_O79TR_r8JroRmUbd056Hs2x4", // uncompressed
                                                                                  // zeros
            "0:0:0:0:0:ffff:c000:0280,t~SUZ6xYqAE2gCw90EnrhS7ait6lh2xPKj2-SSQVm8o9A", // IPv4-mapped
                                                                                      // IPv6
                                                                                      // address
            "::ffff:192.0.2.128,t~SUZ6xYqAE2gCw90EnrhS7ait6lh2xPKj2-SSQVm8o9A", // IPv4-mapped IPv6
                                                                                // address
            "not an ip,", // redact
            "notanip,", // redact
            // Line removed as the test case is no longer needed.
    })
    @ParameterizedTest
    public void hashIp(String input, String expected) {
        MapFunction transform = sanitizer.sanitizerUtils.getHashIp(HashIp.builder().build());

        assertEquals(StringUtils.trimToNull(expected),
                transform.map(input, sanitizer.getJsonConfiguration()));
    }

    @SneakyThrows
    @CsvSource(value = {
            "123.234.252.12,p~7USliSM4GiS0Xfk1DXIAH-4nK-UkLJlSAA_5ZqQh_CJStJlrfaIPHLZUvx-dHHQp",
            "10.0.0.1,p~3BU4goNN07w3ofq8v5ig2enxSWj9xnAnPOThel4mHTmrZBJVaY3CjxNEDJYfGEk_", ",",
            "not an ip," // redact
    })
    @ParameterizedTest
    public void encryptIp(String input, String expected) {
        MapFunction transform = sanitizer.sanitizerUtils.getEncryptIp(EncryptIp.builder().build());


        String encrypted = (String) transform.map(input, sanitizer.getJsonConfiguration());


        assertEquals(StringUtils.trimToNull(expected), encrypted);


        if (StringUtils.isNotBlank(expected)) {
            MapFunction hashTransform =
                    sanitizer.sanitizerUtils.getHashIp(HashIp.builder().build());
            String formattedHash =
                    (String) hashTransform.map(input, sanitizer.getJsonConfiguration());

            byte[] hash = pseudonymEncoder.decode(formattedHash).getHash();

            Base64.Encoder base64encoder = Base64.getUrlEncoder().withoutPadding();
            String withoutPrefix =
                    encrypted.substring(UrlSafeTokenPseudonymEncoder.REVERSIBLE_PREFIX.length());
            byte[] decoded = Base64.getUrlDecoder().decode(withoutPrefix.getBytes());


            assertEquals(base64encoder.encodeToString(hash),
                    base64encoder.encodeToString(Arrays.copyOfRange(decoded, 0,
                            Sha256DeterministicTokenizationStrategy.HASH_SIZE_BYTES)));

            UrlSafeTokenPseudonymEncoder encoder = new UrlSafeTokenPseudonymEncoder();
            assertTrue(encoder.canBeDecoded(encrypted));
            Pseudonym decodedPseudonym = encoder.decode(encrypted);
            assertEquals(
                    Base64.getUrlEncoder().withoutPadding()
                            .encodeToString(decodedPseudonym.getHash()),
                    Base64.getUrlEncoder().withoutPadding().encodeToString(hash));
        }
    }

    @Test
    public void pathForRuleMatching_withoutTargetHostOrInboundRouting() {
        when(apiModeConfig.getRequestPathPrefixToTrim()).thenReturn(Optional.empty());
        assertEquals("/path", sanitizer.pathForRuleMatching("/path"));
    }

    @Test
    public void pathForRuleMatching_stripsTargetHostPathPrefix() {
        sanitizer.targetHostPath = "/api/v1";
        when(apiModeConfig.getRequestPathPrefixToTrim()).thenReturn(Optional.empty());
        assertEquals("/path", sanitizer.pathForRuleMatching("/api/v1/path"));

        // only at beginning of path
        assertEquals("/path/api/v1", sanitizer.pathForRuleMatching("/api/v1/path/api/v1"));
        assertEquals("/path/api/v1", sanitizer.pathForRuleMatching("/path/api/v1"));
    }

    @Test
    public void pathForRuleMatching_stripsTargetHostPathPrefixWithRegexMetacharacters() {
        sanitizer.targetHostPath = "/api/v1.0";
        when(apiModeConfig.getRequestPathPrefixToTrim()).thenReturn(Optional.empty());
        assertEquals("/path", sanitizer.pathForRuleMatching("/api/v1.0/path"));
        assertEquals("/api/v1X0/path", sanitizer.pathForRuleMatching("/api/v1X0/path"));
    }

    @Test
    public void pathForRuleMatching_stripsInboundRoutingPrefix() {
        when(apiModeConfig.getRequestPathPrefixToTrim()).thenReturn(Optional.of("/v1/"));
        assertEquals("/users", sanitizer.pathForRuleMatching("/v1/psoxy-test/users"));
    }

    @Test
    public void pathForRuleMatching_stripsTargetHostBeforeInboundRouting() {
        sanitizer.targetHostPath = "/calendar/v3";
        when(apiModeConfig.getRequestPathPrefixToTrim()).thenReturn(Optional.of("/v1/"));
        assertEquals("/users",
                sanitizer.pathForRuleMatching("/calendar/v3/v1/psoxy-test/users"));
    }


    @ParameterizedTest
    @ValueSource(strings = {
            "https://admin.googleapis.com/admin/reports/v1/activity/users/p~nVPSMYD7ZO_ptGIMJ65TAFo5_vVVQQ2af5Bfg7bW0Jq9JIOXfBWhts_zA5Ns0r4m/applications/gemini_in_workspace_apps",})
    public void pseudonymsInPath(String url) throws Exception {
        Endpoint endpoint = Endpoint.builder().pathTemplate(
                "/admin/reports/v1/activity/users/{userKey}/applications/gemini_in_workspace_apps")
                .allowedQueryParams(List.of("foo")).build();

        Map.Entry<Endpoint, Pattern> entry =
                Map.entry(endpoint, Pattern.compile(sanitizer.effectiveRegex(endpoint)));

        sanitizer = sanitizerFactory.create(
                PrebuiltSanitizerRules.DEFAULTS
                        .get("gemini-in-workspace-apps" + ConfigRulesModule.NO_APP_IDS_SUFFIX),
                sanitizer.pseudonymizer);

        assertTrue(sanitizer.getHasPathTemplateMatchingUrl(new URL(url)).test(entry));

        assertTrue(sanitizer.getEndpoint("GET", new URL(url)).isPresent());

    }

    @SneakyThrows
    @Test
    public void terminatesIfException() {
            String jsonString = new String(TestUtils.getData(
                "sources/google-workspace/gmail/example-api-responses/original/message.json"));

            // causes an NPE in async execution of the sanitization
            // this is example of possible exception that can cause it to hang
            sanitizer.objectMapper = null;
            sanitizer.setSanitizationTimeout(Duration.ofSeconds(1));

            assertThrows(NullPointerException.class, () -> {
                sanitizer.sanitize("GET",
                    new URL("https", "gmail.googleapis.com",
                        "/gmail/v1/users/me/messages/17c3b1911726ef3f\\?format=metadata"),
                    jsonString);
            });
    }

    @SneakyThrows
    @Test
    void allowedRequestHeaders_combinesRulesAndEndpoint() {
        URL url = new URL("https://api.example.com/test");

        RESTApiSanitizerImpl strictSanitizer = sanitizerFactory.create(Rules2.builder()
                .allowedRequestHeaders(Arrays.asList("Global-Header"))
                .endpoint(Endpoint.builder()
                        .pathRegex("^/test$")
                        .allowedMethods(Collections.singleton("GET"))
                        .allowedRequestHeaders(Set.of("Endpoint-Header"))
                        .allowedRequestHeadersToForward(Arrays.asList("Forward-Header"))
                        .build())
                .build(), sanitizer.pseudonymizer);

        Optional<Collection<String>> headersOptional = strictSanitizer.getAllowedRequestHeaders("GET", url);

        assertTrue(headersOptional.isPresent());
        Collection<String> headers = headersOptional.get();

        // ruleSet allowedHeaders are on top of the ones from the endpoint
        assertTrue(headers.contains("Global-Header"));
        assertTrue(headers.contains("Endpoint-Header"));
        assertTrue(headers.contains("Forward-Header"));
        assertEquals(3, headers.size());

        // verify order: Global first
        Iterator<String> it = headers.iterator();
        assertEquals("Global-Header", it.next());
    }

}
