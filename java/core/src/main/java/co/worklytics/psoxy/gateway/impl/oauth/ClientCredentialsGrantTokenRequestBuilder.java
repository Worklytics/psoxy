package co.worklytics.psoxy.gateway.impl.oauth;

import java.io.IOException;
import java.io.StringReader;
import java.security.PrivateKey;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Base64;
import java.util.HashMap;
import java.util.HexFormat;
import java.util.LinkedList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.Optional;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;
import java.util.logging.Level;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import javax.inject.Inject;
import javax.inject.Provider;
import org.apache.commons.lang3.StringUtils;
import org.bouncycastle.asn1.ASN1Primitive;
import org.bouncycastle.asn1.pkcs.PKCSObjectIdentifiers;
import org.bouncycastle.asn1.pkcs.PrivateKeyInfo;
import org.bouncycastle.asn1.pkcs.RSAPrivateKey;
import org.bouncycastle.asn1.x509.AlgorithmIdentifier;
import org.bouncycastle.openssl.PEMKeyPair;
import org.bouncycastle.openssl.PEMParser;
import org.bouncycastle.openssl.jcajce.JcaPEMKeyConverter;
import com.google.api.client.http.HttpContent;
import com.google.api.client.http.UrlEncodedContent;
import com.google.api.client.json.JsonFactory;
import com.google.api.client.json.webtoken.JsonWebSignature;
import com.google.api.client.json.webtoken.JsonWebToken;
import com.google.common.annotations.VisibleForTesting;
import co.worklytics.psoxy.gateway.ConfigService;
import co.worklytics.psoxy.gateway.OncePerInstanceLogger;
import co.worklytics.psoxy.gateway.QuantumReadinessWarnings;
import co.worklytics.psoxy.gateway.RequiresConfiguration;
import co.worklytics.psoxy.gateway.SecretStore;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.SneakyThrows;
import lombok.extern.java.Log;

/**
 * implementation of an Access Token Request (per RFC6749 4.4.2) authenticated by an assertion (RFC 7521)
 * based on private key id + private key secret for building the JWT assertion to use
 * <p>
 * see
 * - <a href="https://datatracker.ietf.org/doc/html/rfc7521">...</a>
 * - <a href="https://datatracker.ietf.org/doc/html/rfc6749#section-4.4.2">...</a>
 *
 * <p>The {@code jwt_assertion} flow signs a client assertion. {@code CLIENT_ASSERTION_ALGORITHM}
 * selects the JOSE {@code alg} when set. When it is unset, an EC private key's curve selects
 * {@code ES256}, {@code ES384}, or {@code ES512}. An RSA private key does not carry a hash
 * algorithm, and the certificate signature algorithm is not read, so the alg stays
 * {@code RS256}. An instance logs once for a smaller classical size (RSA below 3072 bits, a
 * curve other than P-384, or {@code RS256} / {@code PS256} / {@code ES256}). RSA and ECDSA
 * are not quantum-resistant at any size. The {@code client_secret} flow does not sign an
 * assertion.
 */
@Log
@NoArgsConstructor(onConstructor_ = @Inject)
public class ClientCredentialsGrantTokenRequestBuilder
        implements OAuthRefreshTokenSourceAuthStrategy.TokenRequestBuilder, RequiresConfiguration {

    public static final String GRANT_TYPE = "client_credentials";

    public enum ConfigProperty implements ConfigService.ConfigProperty {
        PRIVATE_KEY_ID,
        PRIVATE_KEY,
        TOKEN_SCOPE,
        //NOTE: you should configure this as a secret in Secret Manager
        CLIENT_SECRET,
        // Define how the client credentials are set; by default is based on certificate to ensure compatibility with previous versions
        CREDENTIALS_FLOW,
        // JOSE alg for the jwt_assertion flow. Unset means RS256.
        CLIENT_ASSERTION_ALGORITHM
    }

    enum CredentialFlowType {
        // https://www.rfc-editor.org/rfc/rfc6749
        CLIENT_SECRET,
        // https://www.rfc-editor.org/rfc/rfc7523
        JWT_ASSERTION,
        ;

        static Optional<CredentialFlowType> parse(String configValue) {
            if (configValue == null || configValue.isEmpty()) {
                return Optional.empty();
            }
            return switch (configValue.toLowerCase(Locale.ROOT)) {
                case "client_secret" -> Optional.of(CLIENT_SECRET);
                case "jwt_assertion" -> Optional.of(JWT_ASSERTION);
                default ->
                    throw new IllegalArgumentException("Unknown credential flow type configured: " + configValue);
            };
        }
    }

    // 'client_credentials' is MSFT (this is also the 'default' per RFC 6749 4.4)
    // for Google, this is AuthUtils.JWT_BEARER_GRANT_TYPE ("urn:ietf:params:oauth:grant-type:jwt-bearer")
    // - a legit 'extension' to the RFC, allowed under RFC 6749 4.5
    // see: https://datatracker.ietf.org/doc/html/rfc6749#section-4.5
    @Getter(onMethod_ = @Override)
    private final String grantType = GRANT_TYPE;

    //for Google, this is "assertion"
    // see: https://datatracker.ietf.org/doc/html/rfc7521#section-4.2
    private static final String PARAM_CLIENT_ID = "client_id";
    private static final String PARAM_CLIENT_ASSERTION = "client_assertion";
    // see: https://datatracker.ietf.org/doc/html/rfc7521#section-4.2
    private static final String PARAM_CLIENT_ASSERTION_TYPE = "client_assertion_type";
    private static final String CLIENT_ASSERTION_TYPE_JWT = "urn:ietf:params:oauth:client-assertion-type:jwt-bearer";

    //https://datatracker.ietf.org/doc/html/rfc6749#section-4.4.2
    private static final String PARAM_SCOPE = "scope";
    private static final String PARAM_GRANT_TYPE = "grant_type";

    //the jwt assertion
    final Duration DEFAULT_EXPIRATION_DURATION = Duration.ofMinutes(5);

    @Inject
    OAuthRefreshTokenSourceAuthConfig oauthConfig;
    @Inject
    ClientCredentialsGrantConfig clientCredentialsGrantConfig;
    @Inject
    SecretStore secretStore;
    @Inject
    JsonFactory jsonFactory;
    @Inject
    Clock clock;
    @Inject
    Provider<UUID> uuidGenerator;
    @Inject
    OncePerInstanceLogger oncePerInstanceLogger;

    @Override
    public Set<ConfigService.ConfigProperty> getRequiredConfigProperties() {
        if (getCredentialsType() == CredentialFlowType.CLIENT_SECRET) {
            return Set.of(
                    OAuthRefreshTokenSourceAuthStrategy.ConfigProperty.CLIENT_ID,
                    ConfigProperty.CLIENT_SECRET
            );
        } else {
            return Set.of(
                    OAuthRefreshTokenSourceAuthStrategy.ConfigProperty.REFRESH_ENDPOINT, //should be redundant with strategy, but nonetheless req'd here too
                    OAuthRefreshTokenSourceAuthStrategy.ConfigProperty.CLIENT_ID,
                    ConfigProperty.PRIVATE_KEY_ID,
                    ConfigProperty.PRIVATE_KEY
            );
        }
    }

    @Override
    public Set<ConfigService.ConfigProperty> getAllConfigProperties() {
        return Set.of(ConfigProperty.values());
    }

    @SneakyThrows
    public HttpContent buildPayload() {

        Map<String, String> data;

        // TODO: refactor, to avoid this "mode" thing
        if (getCredentialsType().equals(CredentialFlowType.CLIENT_SECRET)) {
            data = buildClientSecretPayload();
        } else {
            data = buildJWTPayload();
        }

        return new UrlEncodedContent(data);
    }

    /**
     * build JWT assertion to authenticate client based on config
     *
     * @param clientId both subject + issuer of token
     * @param audience for the token (the endpoint/service being called)
     * @return JWT assertion as a string
     */
    @SneakyThrows
    protected String buildJwtAssertion(String clientId, String audience) {
        //https://docs.microsoft.com/en-us/azure/active-directory/develop/active-directory-certificate-credentials
        PrivateKey privateKey = getPrivateKey();
        ClientAssertionAlgorithm algorithm = clientCredentialsGrantConfig.resolveAlgorithm(privateKey);
        algorithmConstraintError(algorithm).ifPresent(message -> {
            throw new IllegalArgumentException(message);
        });

        JsonWebSignature.Header header = new JsonWebSignature.Header();
        header.setType("JWT");
        header.setAlgorithm(algorithm.getJoseName());

        setJWTCustomHeaders(header);

        JsonWebToken.Payload payload = buildPayload(clientId, audience);
        String keyMismatch = algorithm.keyMismatch(privateKey);
        if (keyMismatch != null) {
            throw new IllegalArgumentException(keyMismatch);
        }

        return algorithm.sign(privateKey, jsonFactory, header, payload);
    }

    /**
     * GitHub's certificate grant overrides this. Microsoft accepts the configured alg.
     */
    protected Optional<String> algorithmConstraintError(ClientAssertionAlgorithm algorithm) {
        return Optional.empty();
    }

    /**
     * True when the token endpoint requires {@code RS256} and rejects a stronger alg.
     */
    protected boolean peerRequiresRs256() {
        return false;
    }

    @VisibleForTesting
    void setJWTCustomHeaders(JsonWebSignature.Header header) {
        String configuredValue = secretStore.getConfigPropertyOrError(ConfigProperty.PRIVATE_KEY_ID);

        // these private key ids are fingerprints generated by openssl tooling. we've seen on
        // some systems that fingerprints end up with extra garbage.
        configuredValue = StringUtils.trimToEmpty(configuredValue);

        // some versions of openssl prefix the fingerprint with "sha1 Fingerprint=" which we don't trim properly
        configuredValue = StringUtils.removeStart(configuredValue, "sha1 Fingerprint=");

        //openssl formats with : between each hex-encoded byte; our helper scripts cleanup, but just in case:
        configuredValue = StringUtils.replaceChars(configuredValue, ":", "");

        header.setX509Thumbprint(encodeKeyId(configuredValue));
    }

    private Map<String, String> buildClientSecretPayload() {
        Map<String, String> data = new HashMap<>();

        data.put("grant_type", getGrantType());
        data.put("client_id", getClientId());
        data.put("client_secret",
            secretStore.getConfigPropertyOrError(ConfigProperty.CLIENT_SECRET));

        return data;
    }

    private Map<String, String> buildJWTPayload() {
        //implementation of:
        // https://docs.microsoft.com/en-us/azure/active-directory/develop/v2-oauth2-client-creds-grant-flow#get-a-token

        String oauthClientId = getClientId();
        String tokenEndpoint =
            oauthConfig.getRefreshEndpoint().orElseThrow(() -> new IllegalStateException(
                "Missing required config: "
                    + OAuthRefreshTokenSourceAuthStrategy.ConfigProperty.REFRESH_ENDPOINT));

        Map<String, String> data = new TreeMap<>();
        //https://datatracker.ietf.org/doc/html/rfc6749#section-4.4.2
        data.put(PARAM_GRANT_TYPE, "client_credentials");
        clientCredentialsGrantConfig.getTokenScope()
                .ifPresent(r -> data.put(PARAM_SCOPE, r)); // 'scope' param is optional, per RFC

        //https://datatracker.ietf.org/doc/html/rfc7521#section-4.2
        data.put(PARAM_CLIENT_ASSERTION_TYPE, CLIENT_ASSERTION_TYPE_JWT);
        data.put(PARAM_CLIENT_ASSERTION, buildJwtAssertion(oauthClientId, tokenEndpoint));
        data.put(PARAM_CLIENT_ID, oauthClientId);

        return data;
    }

    private JsonWebToken.Payload buildPayload(String clientId, String audience) {
        JsonWebToken.Payload payload = new JsonWebToken.Payload();
        Instant currentTime = clock.instant();

        payload.setAudience(audience);

        payload.setIssuer(clientId);
        payload.setSubject(clientId);

        payload.setJwtId(uuidGenerator.get().toString()); // MSFT docs say a random GUID, which is what they call UUID

        payload.setIssuedAtTimeSeconds(currentTime.getEpochSecond());
        payload.setExpirationTimeSeconds(currentTime.plus(DEFAULT_EXPIRATION_DURATION).getEpochSecond());
        return payload;
    }

    //implements encoding X.509 certificate hash (also known as the cert's SHA-1 thumbprint) as a
    // Base64url string value, which is how MSFT wants it in their JWT assertions
    @SneakyThrows
    @VisibleForTesting
    String encodeKeyId(String hexKey) {
        byte[] fromHex =  HexFormat.of().parseHex(hexKey);
        return Base64.getUrlEncoder().encodeToString(fromHex);
    }

    /**
     * get private key to be used to sign the JWT assertion
     * @return the private key
     * @throws IOException if cannot read/parse
     * @throws NoSuchElementException if no private key is configured in the secret store
     */
    @VisibleForTesting
    PrivateKey getPrivateKey() throws IOException {
        ConfigService.ConfigValueWithMetadata value = secretStore.getConfigPropertyWithMetadata(ConfigProperty.PRIVATE_KEY)
            .orElseThrow(() -> new NoSuchElementException("No PRIVATE_KEY found in secret store"));

        value.getLastModifiedDate().ifPresent(lastModified -> {
            if (lastModified.isBefore(clock.instant().minus(180, ChronoUnit.DAYS))) {
                log.log(Level.WARNING, "Private key last modified in secret store more than 180 days ago, may be expired");
            }
        });


        if (StringUtils.isBlank(value.getValue())) {
            throw new IOException("Private key is blank in secret store");
        }

        String keyAsString = StringUtils.trimToEmpty(value.getValue());

        String base64DecodedKey;
        try {
            base64DecodedKey = new String(Base64.getDecoder().decode(keyAsString.getBytes()));
        } catch (IllegalArgumentException e) {
            base64DecodedKey = null;
        }

        List<String> possibleKeys =
        Stream.of(keyAsString, base64DecodedKey)
            .filter(StringUtils::isNotBlank)
            .collect(Collectors.toList());

        List<Exception> exceptionsSeen = new LinkedList<>();
        for (String possibleKey : possibleKeys) {
            try {
                PrivateKey privateKey = parsePrivateKey(possibleKey);
                // Once per distinct message on this instance. Token refresh calls this again;
                // the same key must not log on every request.
                warnIfDeprecated(privateKey);
                return privateKey;
            } catch (Exception pkcs1e) {
                // suppress, but capture in case ALL fail
                exceptionsSeen.add(pkcs1e);
            }
        }
        throw new IllegalArgumentException("Could not parse value of private key found in secret store", exceptionsSeen.stream().findAny().orElse(null));
    }

    @VisibleForTesting
    PrivateKey parsePrivateKey(String pemString) throws Exception {
        try (PEMParser pemParser = new PEMParser(new StringReader(pemString))) {
            Object object = pemParser.readObject();
            if (object == null) {
                throw new IllegalArgumentException("PEMParser returned null");
            }

            JcaPEMKeyConverter converter = new JcaPEMKeyConverter().setProvider("BC");

            if (object instanceof PEMKeyPair) {
                return converter.getKeyPair((PEMKeyPair) object).getPrivate();
            } else if (object instanceof PrivateKeyInfo) {
                // Convert PKCS#8 (header '-----BEGIN PRIVATE KEY-----') to PrivateKey
                return converter.getPrivateKey((PrivateKeyInfo) object);
            } else if (object instanceof RSAPrivateKey) {
                // Convert PKCS#1 (header '-----BEGIN RSA PRIVATE KEY-----') to PKCS#8 (header '-----BEGIN PRIVATE KEY-----')
                RSAPrivateKey rsa = (RSAPrivateKey) object;
                ASN1Primitive primitive = rsa.toASN1Primitive();
                byte[] encoded = primitive.getEncoded();
                PrivateKeyInfo pkcs8 = new PrivateKeyInfo(
                    new AlgorithmIdentifier(PKCSObjectIdentifiers.rsaEncryption),
                    ASN1Primitive.fromByteArray(encoded));
                return converter.getPrivateKey(pkcs8);
            } else {
                throw new IllegalArgumentException("Unsupported key format: " + object.getClass());
            }
        }
    }

    @Override
    public List<String> validateConfigValues() {
        List<String> errors = new ArrayList<>();

        if (getCredentialsType() == CredentialFlowType.CLIENT_SECRET) {
            if (StringUtils.isBlank(secretStore.getConfigPropertyOrError(ConfigProperty.CLIENT_SECRET))) {
                errors.add("Blank CLIENT_SECRET in secret store");
            }
        } else {
            if (StringUtils.isBlank(secretStore.getConfigPropertyOrError(ConfigProperty.PRIVATE_KEY_ID))) {
                errors.add("Blank PRIVATE_KEY_ID in secret store");
            }
            if (StringUtils.isBlank(secretStore.getConfigPropertyOrError(ConfigProperty.PRIVATE_KEY))) {
                errors.add("Blank PRIVATE_KEY in secret store");
            }
            // parse the private key to ensure it is valid
            try {
                PrivateKey privateKey = getPrivateKey();
                ClientAssertionAlgorithm algorithm = clientCredentialsGrantConfig.resolveAlgorithm(privateKey);
                algorithmConstraintError(algorithm).ifPresent(errors::add);
                String keyMismatch = algorithm.keyMismatch(privateKey);
                if (keyMismatch != null) {
                    errors.add(keyMismatch);
                }
            } catch (IOException e) {
                errors.add("Invalid PRIVATE_KEY in secret store: " + e.getMessage());
            }
        }

        return errors;
    }


    private CredentialFlowType getCredentialsType() {
        return clientCredentialsGrantConfig.getCredentialsFlow()
            .orElse(CredentialFlowType.JWT_ASSERTION);
    }

    private void warnIfDeprecated(PrivateKey privateKey) {
        ClientAssertionAlgorithm algorithm = clientCredentialsGrantConfig.resolveAlgorithm(privateKey);
        QuantumReadinessWarnings.clientAssertion(algorithm.getJoseName(), privateKey, peerRequiresRs256())
            .ifPresent(message -> oncePerInstanceLogger.warning(log, message));
    }

    private String getClientId() {
        return oauthConfig.getClientId()
            .orElseGet(() -> secretStore.getConfigPropertyOrError(
                OAuthRefreshTokenSourceAuthStrategy.ConfigProperty.CLIENT_ID));
    }
}
