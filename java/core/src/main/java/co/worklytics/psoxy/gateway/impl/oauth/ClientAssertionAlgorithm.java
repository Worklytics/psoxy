package co.worklytics.psoxy.gateway.impl.oauth;

import java.io.IOException;
import java.security.AlgorithmParameters;
import java.security.GeneralSecurityException;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.interfaces.ECPrivateKey;
import java.security.interfaces.RSAPrivateKey;
import java.security.spec.ECGenParameterSpec;
import java.security.spec.ECParameterSpec;
import java.security.spec.MGF1ParameterSpec;
import java.security.spec.PSSParameterSpec;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import com.google.api.client.json.JsonFactory;
import com.google.api.client.json.webtoken.JsonWebSignature;
import com.google.api.client.json.webtoken.JsonWebToken;
import com.google.api.client.util.Base64;
import com.google.api.client.util.StringUtils;
import co.worklytics.psoxy.gateway.QuantumReadinessWarnings;

/**
 * JOSE {@code alg} for an OAuth client assertion.
 *
 * <p>{@code RS256} is the default so existing Microsoft certificate credentials and GitHub App
 * keys keep working. {@code CLIENT_ASSERTION_ALGORITHM} overrides that. When the env var is
 * unset, {@link #detectedFromKey(PrivateKey)} reads an EC key's curve (P-256, P-384, P-521).
 * An RSA private key's algorithm identifier is {@code rsaEncryption} and does not name a hash
 * or padding, and this code does not read a certificate signature algorithm, so an RSA key
 * stays {@code RS256}. Signing uses {@link JsonWebSignature#signUsingRsaSha256} for
 * {@code RS256} and Java {@link Signature} for the others. ECDSA uses the JDK P1363
 * algorithm names, which emit the fixed-width {@code R || S} bytes JWS requires.
 * This enum does not implement RSA or ECDSA itself.
 */
public enum ClientAssertionAlgorithm {
    RS256("RS256", "SHA256withRSA", KeyType.RSA, null, null, null),
    RS384("RS384", "SHA384withRSA", KeyType.RSA, null, null, null),
    RS512("RS512", "SHA512withRSA", KeyType.RSA, null, null, null),
    PS384("PS384", "RSASSA-PSS", KeyType.RSA, new PSSParameterSpec(
        "SHA-384", "MGF1", MGF1ParameterSpec.SHA384, 48, PSSParameterSpec.TRAILER_FIELD_BC),
        null, null),
    ES256("ES256", "SHA256withECDSAinP1363Format", KeyType.EC, null, "secp256r1", "P-256"),
    ES384("ES384", "SHA384withECDSAinP1363Format", KeyType.EC, null, "secp384r1", "P-384"),
    ES512("ES512", "SHA512withECDSAinP1363Format", KeyType.EC, null, "secp521r1", "P-521");

    /**
     * Immutable curve parameters, safe to share across requests. The map is populated once per
     * named curve and then only read.
     */
    private static final Map<String, ECParameterSpec> NAMED_CURVES = new ConcurrentHashMap<>();

    private final String joseName;
    private final String jcaName;
    private final KeyType keyType;
    private final PSSParameterSpec pssParameterSpec;
    private final String namedCurve;
    private final String curveLabel;

    ClientAssertionAlgorithm(String joseName, String jcaName, KeyType keyType,
                              PSSParameterSpec pssParameterSpec, String namedCurve,
                              String curveLabel) {
        this.joseName = joseName;
        this.jcaName = jcaName;
        this.keyType = keyType;
        this.pssParameterSpec = pssParameterSpec;
        this.namedCurve = namedCurve;
        this.curveLabel = curveLabel;
    }

    public String getJoseName() {
        return joseName;
    }

    public static ClientAssertionAlgorithm parse(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException(
                "CLIENT_ASSERTION_ALGORITHM is blank. Allowed values: " + allowedValues() + ".");
        }
        String normalized = raw.trim().toUpperCase(Locale.ROOT);
        for (ClientAssertionAlgorithm algorithm : values()) {
            if (algorithm.joseName.equals(normalized)) {
                return algorithm;
            }
        }
        throw new IllegalArgumentException(
            "Unknown CLIENT_ASSERTION_ALGORITHM: " + raw + ". Allowed values: " + allowedValues() + ".");
    }

    /**
     * JOSE {@code alg} carried by {@code privateKey} when {@code CLIENT_ASSERTION_ALGORITHM} is
     * unset. The named curves P-256, P-384, and P-521 select {@code ES256}, {@code ES384}, and
     * {@code ES512}. Field size alone is not enough: another 256-bit curve is not P-256.
     * Every other key, including RSA, stays {@link #RS256}.
     */
    public static ClientAssertionAlgorithm detectedFromKey(PrivateKey privateKey) {
        if (privateKey instanceof ECPrivateKey ecPrivateKey) {
            for (ClientAssertionAlgorithm algorithm : values()) {
                if (algorithm.namedCurve != null && algorithm.matchesCurve(ecPrivateKey)) {
                    return algorithm;
                }
            }
        }
        return RS256;
    }

    /**
     * @return a configuration error when {@code privateKey} cannot perform this algorithm, or
     * null when the key type matches
     */
    public String keyMismatch(PrivateKey privateKey) {
        String observed = QuantumReadinessWarnings.describePrivateKey(privateKey);
        if (keyType == KeyType.RSA && !(privateKey instanceof RSAPrivateKey)) {
            return "CLIENT_ASSERTION_ALGORITHM " + joseName
                + " requires an RSA private key. Observed " + observed + ".";
        }
        if (keyType == KeyType.EC
            && (!(privateKey instanceof ECPrivateKey ecPrivateKey) || !matchesCurve(ecPrivateKey))) {
            return "CLIENT_ASSERTION_ALGORITHM " + joseName
                + " requires a " + curveLabel + " private key. Observed " + observed + ".";
        }
        return null;
    }

    public String sign(PrivateKey privateKey, JsonFactory jsonFactory, JsonWebSignature.Header header,
                        JsonWebToken.Payload payload) throws GeneralSecurityException, IOException {
        if (this == RS256) {
            return JsonWebSignature.signUsingRsaSha256(privateKey, jsonFactory, header, payload);
        }
        String content = Base64.encodeBase64URLSafeString(jsonFactory.toByteArray(header))
            + "."
            + Base64.encodeBase64URLSafeString(jsonFactory.toByteArray(payload));
        Signature signature = keyType == KeyType.EC
            ? Signature.getInstance(jcaName, "SunEC")
            : Signature.getInstance(jcaName);
        if (pssParameterSpec != null) {
            signature.setParameter(pssParameterSpec);
        }
        signature.initSign(privateKey);
        signature.update(StringUtils.getBytesUtf8(content));
        return content + "." + Base64.encodeBase64URLSafeString(signature.sign());
    }

    /**
     * Compares the curve field, coefficients, generator, order, and cofactor. The seed is
     * ignored because providers encode it differently for the same named curve.
     */
    private boolean matchesCurve(ECPrivateKey privateKey) {
        ECParameterSpec actual = privateKey.getParams();
        if (actual == null || actual.getCurve() == null || actual.getCurve().getField() == null
            || actual.getCurve().getA() == null || actual.getCurve().getB() == null
            || actual.getGenerator() == null || actual.getOrder() == null) {
            return false;
        }
        ECParameterSpec expected = namedCurve(namedCurve);
        return actual.getCurve().getField().getFieldSize() == expected.getCurve().getField().getFieldSize()
            && actual.getCurve().getA().equals(expected.getCurve().getA())
            && actual.getCurve().getB().equals(expected.getCurve().getB())
            && actual.getGenerator().equals(expected.getGenerator())
            && actual.getOrder().equals(expected.getOrder())
            && actual.getCofactor() == expected.getCofactor();
    }

    private static ECParameterSpec namedCurve(String name) {
        ECParameterSpec cached = NAMED_CURVES.get(name);
        if (cached != null) {
            return cached;
        }
        try {
            AlgorithmParameters parameters = AlgorithmParameters.getInstance("EC");
            parameters.init(new ECGenParameterSpec(name));
            ECParameterSpec loaded = parameters.getParameterSpec(ECParameterSpec.class);
            NAMED_CURVES.putIfAbsent(name, loaded);
            return NAMED_CURVES.get(name);
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Cannot load EC curve " + name, e);
        }
    }

    private static String allowedValues() {
        return "RS256, RS384, RS512, PS384, ES256, ES384, ES512";
    }

    private enum KeyType {
        RSA,
        EC
    }
}
