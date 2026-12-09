package co.worklytics.psoxy.gateway;

import java.security.PrivateKey;
import java.security.interfaces.ECPrivateKey;
import java.security.interfaces.RSAPrivateKey;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.logging.Logger;
import com.google.common.annotations.VisibleForTesting;

/**
 * Once-per-instance warnings for authentication strategies that are not quantum-ready.
 *
 * <p>The set of messages already logged lives in this process only. A new Lambda or Cloud
 * Function instance logs again after a cold start. The same message is not logged again on
 * this instance, including across later requests. {@link ConcurrentHashMap#newKeySet()} makes
 * the check thread-safe when concurrent requests hit the strategy together.
 *
 * <p>Key size is read from the {@link PrivateKey} the caller already holds. This class does
 * not parse PEM, generate keys, or sign.
 */
public final class QuantumReadinessWarnings {

    /**
     * IAM {@code signJwt} uses Google's managed service-account key and does not set an
     * algorithm or size.
     */
    public static final String GCP_IAM_SIGN_JWT =
        "GCP IAM signJwt authentication uses the service account's Google-managed key. "
            + "This code does not set the algorithm or key size, so the key stays unspecified RSA "
            + "rather than RSA-3072, P-384, or ML-DSA. "
            + "Lack of quantum readiness is part of why this authentication strategy is non-preferred.";

    private static final Set<String> LOGGED = ConcurrentHashMap.newKeySet();

    private QuantumReadinessWarnings() {
    }

    /**
     * Logs {@code message} at warning the first time this process sees it.
     */
    public static void warnOnce(Logger log, String message) {
        if (LOGGED.add(message)) {
            log.warning(message);
        }
    }

    /**
     * RS256 client assertion (Microsoft certificate credentials and the GitHub certificate grant).
     * The modulus below is whatever PEM was stored; this code does not require a size.
     */
    public static String oauthClientAssertion(PrivateKey privateKey) {
        return "OAuth client assertion signed as RS256 without a key-size check. "
            + "This code does not select or require RSA-3072, P-384, or ML-DSA. "
            + "Observed private key: " + describePrivateKey(privateKey) + ". "
            + "Lack of quantum readiness is part of why this authentication strategy is non-preferred.";
    }

    /**
     * Downloaded GCP service-account JSON key. The algorithm is whatever Google wrote into the file.
     */
    public static String gcpDownloadedServiceAccountKey(PrivateKey privateKey) {
        return "Downloaded GCP service-account JSON key authentication leaves the signing algorithm unspecified. "
            + "This code does not select or require RSA-3072, P-384, or ML-DSA. "
            + "Observed private key: " + describePrivateKey(privateKey) + ". "
            + "Lack of quantum readiness is part of why this authentication strategy is non-preferred.";
    }

    /**
     * Algorithm and size only. Never the key bytes.
     */
    public static String describePrivateKey(PrivateKey privateKey) {
        if (privateKey instanceof RSAPrivateKey rsaPrivateKey) {
            return "RSA-" + rsaPrivateKey.getModulus().bitLength();
        }
        if (privateKey instanceof ECPrivateKey ecPrivateKey) {
            int fieldSize = ecPrivateKey.getParams().getCurve().getField().getFieldSize();
            return "EC-" + fieldSize;
        }
        if (privateKey == null || privateKey.getAlgorithm() == null) {
            return "unspecified";
        }
        return privateKey.getAlgorithm();
    }

    @VisibleForTesting
    public static void resetForTests() {
        LOGGED.clear();
    }
}
