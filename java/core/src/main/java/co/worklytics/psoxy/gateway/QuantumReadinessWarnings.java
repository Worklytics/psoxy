package co.worklytics.psoxy.gateway;

import java.security.PrivateKey;
import java.security.interfaces.ECPrivateKey;
import java.security.interfaces.RSAPrivateKey;
import java.util.Locale;
import java.util.Optional;
import lombok.AccessLevel;
import lombok.NoArgsConstructor;

/**
 * Decides which key sizes and signature algorithms are deprecated as not quantum-ready.
 *
 * <p>RSA-3072 or larger, NIST P-384, and ML-DSA are quantum-ready. RSA moduli below 3072 bits,
 * any other curve, and the JOSE algorithms {@code RS256}, {@code PS256}, and {@code ES256} are
 * not. This class reads the size from a {@link PrivateKey} the caller already holds. It does
 * not parse PEM, generate keys, or sign.
 */
@NoArgsConstructor(access = AccessLevel.PRIVATE)
public final class QuantumReadinessWarnings {

    static final int RSA_QUANTUM_READY_BITS = 3072;
    static final int EC_QUANTUM_READY_FIELD_BITS = 384;

    /**
     * Warning for an OAuth client assertion, or empty when the alg and key are quantum-ready.
     *
     * <p>When {@code peerRequiresRs256} is true (GitHub App JWTs), {@code RS256} itself does not
     * warn once the key is already RSA-3072, P-384, or ML-DSA. GitHub rejects every other alg.
     */
    public static Optional<String> clientAssertion(String joseAlg, PrivateKey privateKey,
                                                   boolean peerRequiresRs256) {
        if (peerRequiresRs256) {
            if (isQuantumReadyKey(privateKey)) {
                return Optional.empty();
            }
            return Optional.of(
                "GitHub App client assertion uses RS256 with private key "
                    + describePrivateKey(privateKey)
                    + ". GitHub requires RS256 and generates the App private key, so this connector is not deprecated and CLIENT_ASSERTION_ALGORITHM must stay unset. "
                    + "RSA moduli below " + RSA_QUANTUM_READY_BITS
                    + " bits, and curves other than P-384, are not quantum-ready. "
                    + "Generate a new GitHub App private key and replace PRIVATE_KEY when GitHub offers an RSA-3072 or stronger key.");
        }
        if (isQuantumReadyKey(privateKey) && isQuantumReadyAlgorithm(joseAlg)) {
            return Optional.empty();
        }
        return Optional.of(
            "OAuth client assertion uses " + joseAlg + " with private key "
                + describePrivateKey(privateKey)
                + ". RSA moduli below " + RSA_QUANTUM_READY_BITS
                + " bits, curves other than P-384, and algorithms RS256, PS256, and ES256 are not quantum-ready. "
                + "Set CLIENT_ASSERTION_ALGORITHM to PS384 or RS384 with an RSA-3072 key, or to ES384 with a P-384 key.");
    }

    /**
     * Warning for a downloaded GCP service-account JSON key, or empty when that key is already
     * RSA-3072 or larger, P-384, or ML-DSA.
     */
    public static Optional<String> gcpDownloadedServiceAccountKey(PrivateKey privateKey) {
        if (isQuantumReadyKey(privateKey)) {
            return Optional.empty();
        }
        return Optional.of(
            "Downloaded GCP service-account key is " + describePrivateKey(privateKey)
                + ", which is not quantum-ready. RSA moduli below " + RSA_QUANTUM_READY_BITS
                + " bits and curves other than P-384 cause this warning. "
                + "Use workload_identity_federation (IAM signJwt) instead of SERVICE_ACCOUNT_KEY. "
                + "signJwt does not take an algorithm; Google signs with the service account's managed key, and we expect Google to move that key to RSA-3072, P-384, or ML-DSA.");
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

    static boolean isQuantumReadyKey(PrivateKey privateKey) {
        if (privateKey instanceof RSAPrivateKey rsaPrivateKey) {
            return rsaPrivateKey.getModulus().bitLength() >= RSA_QUANTUM_READY_BITS;
        }
        if (privateKey instanceof ECPrivateKey ecPrivateKey) {
            return ecPrivateKey.getParams().getCurve().getField().getFieldSize()
                == EC_QUANTUM_READY_FIELD_BITS;
        }
        if (privateKey == null || privateKey.getAlgorithm() == null) {
            return false;
        }
        String algorithm = privateKey.getAlgorithm().toUpperCase(Locale.ROOT).replace("-", "");
        return algorithm.contains("MLDSA");
    }

    static boolean isQuantumReadyAlgorithm(String joseAlg) {
        return switch (joseAlg) {
            case "RS384", "RS512", "PS384", "PS512", "ES384" -> true;
            default -> false;
        };
    }
}
