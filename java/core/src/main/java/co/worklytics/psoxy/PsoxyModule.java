package co.worklytics.psoxy;

import java.time.Clock;
import java.util.Base64;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.logging.Logger;
import java.util.stream.Stream;
import javax.crypto.spec.SecretKeySpec;
import javax.inject.Named;
import javax.inject.Singleton;
import com.avaulta.gateway.pseudonyms.impl.Base64UrlSha256HashPseudonymEncoder;
import com.avaulta.gateway.pseudonyms.impl.UrlSafeTokenPseudonymEncoder;
import com.avaulta.gateway.rules.JsonSchemaFilterUtils;
import com.avaulta.gateway.rules.JsonSchemaValidationUtils;
import com.avaulta.gateway.rules.ParameterSchemaUtils;
import com.avaulta.gateway.rules.PathTemplateUtils;
import com.avaulta.gateway.tokens.DeterministicTokenizationStrategy;
import com.avaulta.gateway.tokens.ReversibleTokenizationStrategy;
import com.avaulta.gateway.tokens.impl.AESReversibleTokenizationStrategy;
import com.avaulta.gateway.tokens.impl.Sha256DeterministicTokenizationStrategy;
import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import com.fasterxml.jackson.dataformat.yaml.YAMLFactory;
import com.fasterxml.jackson.datatype.jdk8.Jdk8Module;
import com.fasterxml.jackson.datatype.jsr310.JavaTimeModule;
import com.google.api.client.http.HttpContent;
import com.google.api.client.json.JsonFactory;
import com.google.api.client.json.gson.GsonFactory;
import com.jayway.jsonpath.Configuration;
import com.jayway.jsonpath.spi.json.JacksonJsonProvider;
import com.jayway.jsonpath.spi.mapper.JacksonMappingProvider;
import co.worklytics.psoxy.gateway.ApiModeConfig;
import co.worklytics.psoxy.gateway.BulkModeConfig;
import co.worklytics.psoxy.gateway.ConfigService;
import co.worklytics.psoxy.gateway.ProxyConfig;
import co.worklytics.psoxy.gateway.ProxyConfigProperty;
import co.worklytics.psoxy.gateway.impl.AwsWifGoogleCloudProcessIdentityConfig;
import co.worklytics.psoxy.gateway.impl.GcpIamSignJwtAuthConfig;
import co.worklytics.psoxy.gateway.impl.GoogleCloudPlatformServiceAccountKeyAuthConfig;
import co.worklytics.psoxy.gateway.impl.oauth.AccountCredentialsGrantConfig;
import co.worklytics.psoxy.gateway.impl.oauth.ClientCredentialsGrantConfig;
import co.worklytics.psoxy.gateway.impl.oauth.OAuthRefreshTokenSourceAuthConfig;
import co.worklytics.psoxy.gateway.impl.oauth.WorkloadIdentityFederationGrantConfig;
import co.worklytics.psoxy.gateway.SecretStore;
import co.worklytics.psoxy.gateway.SourceAuthStrategy;
import co.worklytics.psoxy.gateway.auth.Base64KeyClient;
import co.worklytics.psoxy.gateway.impl.EnvVarsConfigService;
import com.avaulta.gateway.rules.augments.ClassifyProcessor;
import com.avaulta.gateway.rules.augments.GenMetadataBackend;
import com.avaulta.gateway.rules.augments.GenMetadataProcessor;
import co.worklytics.psoxy.gateway.impl.oauth.OAuthRefreshTokenSourceAuthStrategy;
import co.worklytics.psoxy.impl.AugmentProcessor;
import co.worklytics.psoxy.impl.gen.GenMetadataChatModelProvider;
import co.worklytics.psoxy.impl.gen.GenMetadataConfig;
import co.worklytics.psoxy.impl.gen.LangChain4jGenMetadataBackend;
import co.worklytics.psoxy.storage.BulkDataSanitizerFactory;
import co.worklytics.psoxy.storage.impl.BulkDataSanitizerFactoryImpl;
import dagger.Binds;
import dagger.BindsOptionalOf;
import dagger.Module;
import dagger.Provides;
import dagger.multibindings.Multibinds;
import lombok.extern.java.Log;

/**
 * provides implementations for platform-independent dependencies of 'core' module
 */
@Log
@Module(includes = PsoxyModule.Bindings.class)
public class PsoxyModule {


    /**
     * SPI set for cloud chat-model providers (empty in cmd-line / unit tests) plus the
     * {@link GenMetadataBackend} binding. Same nested-{@code Bindings} pattern as
     * {@link FunctionRuntimeModule}.
     */
    @Module
    public abstract static class Bindings {
        @BindsOptionalOf
        abstract Clock clock();

        @Multibinds
        abstract Set<GenMetadataChatModelProvider> chatModelProviders();

        @Binds
        abstract GenMetadataBackend genMetadataBackend(LangChain4jGenMetadataBackend impl);
    }


    @Provides
    @Singleton
    // should be thread-safe
    ObjectMapper providesObjectMapper() {
        ObjectMapper objectMapper = new ObjectMapper();
        objectMapper.registerModule(new JavaTimeModule());
        objectMapper.registerModule(new Jdk8Module());
        objectMapper.configure(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS, false);
        return objectMapper;
    }

    @Provides
    @Singleton
    @Named("ForYAML")
    ObjectMapper providesYAMLObjectMapper() {
        ObjectMapper mapper = new ObjectMapper(new YAMLFactory());
        mapper.registerModule(new JavaTimeModule());
        return mapper;
    }

    @Provides
    @Singleton
    Configuration providesJSONConfiguration(JacksonJsonProvider jacksonJsonProvider,
            JacksonMappingProvider jacksonMappingProvider) {
        // jackson here because it's our common JSON stack, but adds dependency beyond the one pkg'd
        // with JsonPath.
        return Configuration.builder()
                .jsonProvider(jacksonJsonProvider)
                .mappingProvider(jacksonMappingProvider)
                .build();
    }

    /**
     * ObjectMapper backing JsonPath, used to parse/re-serialize the JSON documents the proxy
     * sanitizes.
     *
     * Floating-point numbers are parsed as {@link java.math.BigDecimal} rather than
     * {@link Double}, so they're written back in (essentially) the form in which they were
     * received: {@code 1692158096.299021} stays {@code 1692158096.299021} rather than becoming
     * {@code 1.692158096299021E9}, and no precision is lost. Exponent notation in input remains
     * exponent notation in output (normalized, eg {@code 1.5e9} becomes {@code 1.5E+9}).
     *
     * Copy of the shared mapper, so as not to change numeric types for other consumers (config
     * parsing, auth token responses, etc). Thread-safe once configured.
     */
    @Provides
    @Singleton
    @Named("ForJsonPath")
    ObjectMapper providesJsonPathObjectMapper(ObjectMapper objectMapper) {
        return objectMapper.copy()
                .enable(DeserializationFeature.USE_BIG_DECIMAL_FOR_FLOATS);
    }

    @Provides
    @Singleton
    JacksonJsonProvider jacksonJsonProvider(@Named("ForJsonPath") ObjectMapper objectMapper) {
        return new JacksonJsonProvider(objectMapper);
    }

    @Provides
    @Singleton
    JacksonMappingProvider jacksonMappingProvider(@Named("ForJsonPath") ObjectMapper objectMapper) {
        return new JacksonMappingProvider(objectMapper);
    }

    @Provides
    @Singleton
    JsonFactory jsonFactory() {
        return GsonFactory.getDefaultInstance();
    }

    @Provides
    @Singleton
    static Logger logger() {
        return Logger.getLogger(PsoxyModule.class.getCanonicalName());
    }

    @Provides
    @Singleton
    static SourceAuthStrategy sourceAuthStrategy(ApiModeConfig apiModeConfig,
            Set<SourceAuthStrategy> sourceAuthStrategies) {
        String identifier = apiModeConfig.getSourceAuthStrategyIdentifier()
                .orElseThrow(() -> new IllegalStateException(
                        "No SOURCE_AUTH_STRATEGY_IDENTIFIER configured"));
        return sourceAuthStrategies
                .stream()
                .filter(impl -> Objects.equals(identifier, impl.getConfigIdentifier()))
                .findFirst()
                .orElseThrow(() -> new IllegalStateException(
                        "No SourceAuthStrategy impl matching configured identifier: "
                                + identifier));
    }

    @Provides
    static OAuthRefreshTokenSourceAuthStrategy.TokenRequestBuilder tokenRequestPayloadBuilder(
            OAuthRefreshTokenSourceAuthConfig oauthConfig,
            Set<OAuthRefreshTokenSourceAuthStrategy.TokenRequestBuilder> payloadBuilders) {
        // Final instantiation of configs are per-function. Grant type is dependent of type of auth
        // strategy so might not exist for certain functions.
        // If it is mis-configured will throw NPE at some point
        Optional<String> grantTypeOptional = oauthConfig.getGrantType();
        return grantTypeOptional.map(grantType -> payloadBuilders
                .stream()
                .filter(impl -> Objects.equals(grantType, impl.getGrantType()))
                .findFirst()
                .orElseThrow(() -> new Error(
                        "No TokenRequestPayloadBuilder impl supporting oauth grant type: "
                                + grantType)))
                // return no-op payload builder as Provides can't return null
                .orElse(new OAuthRefreshTokenSourceAuthStrategy.TokenRequestBuilder() {
                    @Override
                    public String getGrantType() {
                        return null;
                    }

                    @Override
                    public HttpContent buildPayload() {
                        return null;
                    }
                });

    }

    @Provides
    static OAuthRefreshTokenSourceAuthStrategy.TokenResponseParser tokenResponseParser(
            OAuthRefreshTokenSourceAuthConfig oauthConfig,
            Set<OAuthRefreshTokenSourceAuthStrategy.TokenResponseParser> tokenParser,
            OAuthRefreshTokenSourceAuthStrategy.TokenResponseParserImpl defaultParser) {
        // Final instantiation of configs are per-function. TOKEN_RESPONSE_TYPE is dependent of type
        // of auth
        // strategy so might not exist for certain functions.
        // If it is mis-configured will throw NPE at some point
        Optional<String> parserNameOptional = oauthConfig.getTokenResponseType();
        return parserNameOptional.map(parseName -> tokenParser
                .stream()
                .filter(impl -> Objects.equals(parseName, impl.getName()))
                .findFirst()
                .orElseThrow(() -> new Error(
                        "No TokenResponseParser impl with name: " + parserNameOptional)))
                // return no-op payload builder as Provides can't return null
                .orElse(defaultParser);

    }



    @Provides
    static BulkDataSanitizerFactory fileHandler(BulkDataSanitizerFactoryImpl fileHandlerStrategy) {
        return fileHandlerStrategy;
    }

    @Provides
    @Singleton
    static ProxyConfig proxyConfig(ConfigService configService) {
        return ProxyConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static OAuthRefreshTokenSourceAuthConfig oauthRefreshTokenSourceAuthConfig(ConfigService configService) {
        return OAuthRefreshTokenSourceAuthConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static ClientCredentialsGrantConfig clientCredentialsGrantConfig(ConfigService configService) {
        return ClientCredentialsGrantConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static AccountCredentialsGrantConfig accountCredentialsGrantConfig(ConfigService configService) {
        return AccountCredentialsGrantConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static WorkloadIdentityFederationGrantConfig workloadIdentityFederationGrantConfig(
            ConfigService configService) {
        return WorkloadIdentityFederationGrantConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static GcpIamSignJwtAuthConfig gcpIamSignJwtAuthConfig(ConfigService configService) {
        return GcpIamSignJwtAuthConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static GoogleCloudPlatformServiceAccountKeyAuthConfig googleCloudPlatformServiceAccountKeyAuthConfig(
            ConfigService configService) {
        return GoogleCloudPlatformServiceAccountKeyAuthConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static AwsWifGoogleCloudProcessIdentityConfig awsWifGoogleCloudProcessIdentityConfig(
            ConfigService configService) {
        return AwsWifGoogleCloudProcessIdentityConfig.fromConfigService(configService);
    }

    @Provides
    @Singleton
    static BulkModeConfig bulkModeConfig(ConfigService configService,
            @Named("ForYAML") ObjectMapper yamlMapper) {
        return BulkModeConfig.fromConfigService(configService, yamlMapper);
    }


    @Provides
    @Singleton
    DeterministicTokenizationStrategy deterministicPseudonymStrategy(SecretStore secretStore) {
        String salt = secretStore.getConfigPropertyOrError(ProxyConfigProperty.PSOXY_SALT);
        return new Sha256DeterministicTokenizationStrategy(salt);
    }

    @Provides
    @Singleton
    ReversibleTokenizationStrategy pseudonymizationStrategy(SecretStore secretStore,
            DeterministicTokenizationStrategy deterministicTokenizationStrategy) {

        String salt = secretStore.getConfigPropertyOrError(ProxyConfigProperty.PSOXY_SALT);
        Optional<SecretKeySpec> keyFromConfig =
                secretStore.getConfigPropertyAsOptional(ProxyConfigProperty.PSOXY_ENCRYPTION_KEY)
                        .map(passkey -> AESReversibleTokenizationStrategy
                                .aesKeyFromPassword(passkey, salt));
        // q: do we need to support actual fully AES keys?

        if (keyFromConfig.isEmpty()) {
            log.warning(
                    "No value for PSOXY_ENCRYPTION_KEY; any transforms depending on it will fail!");
        }

        return AESReversibleTokenizationStrategy.builder()
                .cipherSuite(AESReversibleTokenizationStrategy.CBC)
                .key(keyFromConfig.orElse(null)) // null disables it, which is OK if transforms
                                                 // depending on this aren't used
                .deterministicTokenizationStrategy(deterministicTokenizationStrategy)
                .build();
    }

    @Provides
    @Named("ipEncryptionStrategy")
    @Singleton
    ReversibleTokenizationStrategy ipEncryptionStrategy(SecretStore secretStore,
            @Named("ipHashStrategy") DeterministicTokenizationStrategy deterministicTokenizationStrategy) {
        String salt = secretStore.getConfigPropertyAsOptional(ProxyConfigProperty.SALT_IP)
                .orElse(secretStore.getConfigPropertyOrError(ProxyConfigProperty.PSOXY_SALT));

        Optional<SecretKeySpec> keyFromConfig =
                firstPresent(
                        secretStore
                                .getConfigPropertyAsOptional(ProxyConfigProperty.ENCRYPTION_KEY_IP),
                        secretStore.getConfigPropertyAsOptional(
                                ProxyConfigProperty.PSOXY_ENCRYPTION_KEY))
                                        .map(passkey -> AESReversibleTokenizationStrategy
                                                .aesKeyFromPassword(passkey, salt));
        // q: do we need to support actual fully AES keys?

        if (keyFromConfig.isEmpty()) {
            log.warning(
                    "No value for PSOXY_ENCRYPTION_KEY; any transforms depending on it will fail!");
        }

        return AESReversibleTokenizationStrategy.builder()
                .cipherSuite(AESReversibleTokenizationStrategy.CBC)
                .key(keyFromConfig.orElse(null)) // null disables it, which is OK if transforms
                                                 // depending on this aren't used
                .deterministicTokenizationStrategy(deterministicTokenizationStrategy)
                .build();
    }

    @Provides
    @Named("emailDomains")
    @Singleton
    ReversibleTokenizationStrategy emailDomainsEncryptionStrategy(SecretStore secretStore,
            @Named("emailDomains") DeterministicTokenizationStrategy deterministicTokenizationStrategy) {
        String salt = secretStore
                .getConfigPropertyAsOptional(ProxyConfigProperty.SALT_EMAIL_DOMAINS)
                .orElse(secretStore.getConfigPropertyOrError(ProxyConfigProperty.PSOXY_SALT));

        Optional<SecretKeySpec> keyFromConfig =
                firstPresent(
                        secretStore.getConfigPropertyAsOptional(
                                ProxyConfigProperty.ENCRYPTION_KEY_EMAIL_DOMAINS),
                        secretStore.getConfigPropertyAsOptional(
                                ProxyConfigProperty.PSOXY_ENCRYPTION_KEY))
                                        .map(passkey -> AESReversibleTokenizationStrategy
                                                .aesKeyFromPassword(passkey, salt));
        // q: do we need to support actual fully AES keys?

        if (keyFromConfig.isEmpty()) {
            log.warning(
                    "No value for PSOXY_ENCRYPTION_KEY; any transforms depending on it will fail!");
        }

        return AESReversibleTokenizationStrategy.builder()
                .cipherSuite(AESReversibleTokenizationStrategy.CBC)
                .key(keyFromConfig.orElse(null)) // null disables it, which is OK if transforms
                                                 // depending on this aren't used
                .deterministicTokenizationStrategy(deterministicTokenizationStrategy)
                .build();
    }

    @Provides
    @Named("ipHashStrategy")
    @Singleton
    DeterministicTokenizationStrategy deterministicTokenizationStrategy(SecretStore secretStore) {
        String salt = secretStore.getConfigPropertyAsOptional(ProxyConfigProperty.SALT_IP)
                .orElse(secretStore.getConfigPropertyOrError(ProxyConfigProperty.PSOXY_SALT));

        return new Sha256DeterministicTokenizationStrategy(salt);
    }



    @Provides
    @Named("emailDomains")
    @Singleton
    DeterministicTokenizationStrategy deterministicTokenizationStrategyEmailDomains(
            SecretStore secretStore) {
        String salt = secretStore
                .getConfigPropertyAsOptional(ProxyConfigProperty.SALT_EMAIL_DOMAINS)
                .orElse(secretStore.getConfigPropertyOrError(ProxyConfigProperty.PSOXY_SALT));

        return new Sha256DeterministicTokenizationStrategy(salt);
    }

    @Provides
    @Singleton
    UrlSafeTokenPseudonymEncoder urlSafeTokenPseudonymEncoder() {
        return new UrlSafeTokenPseudonymEncoder();
    }

    @Provides
    @Singleton
    Base64UrlSha256HashPseudonymEncoder base64UrlSha256HashPseudonymEncoder() {
        return new Base64UrlSha256HashPseudonymEncoder();
    }


    @Provides
    @Singleton
    JsonSchemaFilterUtils schemaRuleUtils(EnvVarsConfigService envVarsConfigService) {
        ObjectMapper objectMapper = new ObjectMapper()
                .registerModule(new JavaTimeModule())
                .configure(SerializationFeature.WRITE_DATES_AS_TIMESTAMPS, false);

        // TODO: probably more proper to override with a 'development' module of some kind
        JsonSchemaFilterUtils.Options.OptionsBuilder options =
                JsonSchemaFilterUtils.Options.builder();
        options.logRedactions(envVarsConfigService.isDevelopment());
        options.exemptPropertyPrefix(AugmentProcessor.AUGMENT_PROPERTY_PREFIX);

        return new JsonSchemaFilterUtils(objectMapper, options.build());
    }

    @Provides
    @Singleton
    ParameterSchemaUtils parameterSchemaUtils() {
        return new ParameterSchemaUtils();
    }

    @Provides
    @Singleton
    JsonSchemaValidationUtils jsonSchemaValidationUtils() {
        return new JsonSchemaValidationUtils();
    }

    @Provides
    Pseudonymizer pseudonymizer(PseudonymizerImplFactory factory,
            ProxyConfig proxyConfig) {
        return factory.create(factory.buildOptions(proxyConfig));
    }

    @Provides
    @Singleton
    PathTemplateUtils pathTemplateUtils() {
        return new PathTemplateUtils();
    }


    // TODO: utils method for this somewhere??
    @SafeVarargs
    final <T> Optional<T> firstPresent(Optional<T>... optionals) {
        return Stream.of(optionals).filter(Optional::isPresent).findFirst()
                .orElse(Optional.empty());
    }

    @Provides
    Base64KeyClient base64KeyClient() {
        return new Base64KeyClient();
    }

    @Provides
    Base64.Encoder provideBase64Encoder() {
        return Base64.getEncoder();
    }

    @Provides
    @Singleton
    static GenMetadataProcessor genMetadataProcessor(GenMetadataBackend genMetadataBackend,
                                                     ObjectMapper objectMapper,
                                                     GenMetadataConfig genMetadataConfig,
                                                     JsonSchemaValidationUtils jsonSchemaValidationUtils) {
        return new GenMetadataProcessor(genMetadataBackend, objectMapper,
            genMetadataConfig.getMaxAttempts(), jsonSchemaValidationUtils);
    }

    @Provides
    @Singleton
    static ClassifyProcessor classifyProcessor(GenMetadataBackend genMetadataBackend,
                                               ObjectMapper objectMapper,
                                               GenMetadataConfig genMetadataConfig) {
        return new ClassifyProcessor(genMetadataBackend, objectMapper,
            genMetadataConfig.getMaxAttempts());
    }
}
