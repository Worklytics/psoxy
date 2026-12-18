package co.worklytics.psoxy.gateway;

import java.security.PrivateKey;
import java.security.interfaces.ECPrivateKey;
import java.security.interfaces.RSAPrivateKey;
import java.util.Locale;
import java.util.Optional;
import lombok.AccessLevel;
import lombok.NoArgsConstructor;

/**
 * Decides when a signature size or algorithm should log.
 *
 * <p>RSA and ECDSA are not quantum-resistant at any size. Shor's algorithm breaks them.
 * ML-DSA is a post-quantum signature. This proxy cannot sign it yet, and these token
 * endpoints do not accept it, so there is no quantum-resistant alternative on these paths
 * today. RSA-3072 or larger and NIST P-384 are larger classical sizes. {@code RS384},
 * {@code RS512}, {@code PS384}, {@code PS512}, and {@code ES384} are larger classical
 * hashes. None of those is quantum-resistant. This class reads the size from a
 * {@link PrivateKey} the caller already holds. It does not parse PEM, generate keys, or sign.
 */
@NoArgsConstructor(access = AccessLevel.PRIVATE)
public final class QuantumReadinessWarnings {

    static final int RSA_CLASSICAL_BAR_BITS = 3072;
    static final int EC_CLASSICAL_BAR_FIELD_BITS = 384;

    private static final String NOT_QUANTUM_RESISTANT =
        "RSA and ECDSA are not quantum-resistant at any size. "
            + "ML-DSA is a post-quantum signature, and these peers do not accept it today, "
            + "so there is no quantum-resistant alternative on this path. ";

    /**
     * Warning for an OAuth client assertion, or empty when the key and hash are already at the
     * larger classical size. That empty result is not a quantum-resistance claim.
     *
     * <p>When {@code peerRequiresRs256} is true (GitHub App JWTs), this returns empty. RS256 is
     * the only algorithm GitHub accepts, and GitHub generates the App private key, so there is
     * no stronger alternative today and the connector does not warn.
     */
    public static Optional<String> clientAssertion(String joseAlg, PrivateKey privateKey,
                                                   boolean peerRequiresRs256) {
        if (peerRequiresRs256) {
            return Optional.empty();
        }
        if (meetsClassicalBar(privateKey) && usesLargerClassicalHash(joseAlg)) {
            return Optional.empty();
        }
        return Optional.of(
            "OAuth client assertion uses " + joseAlg + " with private key "
                + describePrivateKey(privateKey)
                + ". " + NOT_QUANTUM_RESISTANT
                + "RSA moduli below " + RSA_CLASSICAL_BAR_BITS
                + " bits, curves other than P-384, and algorithms RS256, PS256, and ES256 are the smaller classical choices. "
                + largerClassicalSignature(privateKey));
    }

    /**
     * Warning for a downloaded GCP service-account JSON key, or empty when that key is already
     * RSA-3072 or larger, P-384, or ML-DSA. An empty result for RSA-3072 or P-384 is a larger
     * classical key, not a quantum-resistant one.
     */
    public static Optional<String> gcpDownloadedServiceAccountKey(PrivateKey privateKey) {
        if (meetsClassicalBar(privateKey)) {
            return Optional.empty();
        }
        return Optional.of(
            "Downloaded GCP service-account key is " + describePrivateKey(privateKey)
                + ". " + NOT_QUANTUM_RESISTANT
                + "RSA moduli below " + RSA_CLASSICAL_BAR_BITS
                + " bits and curves other than P-384 are the smaller classical sizes that cause this warning. "
                + "RSA-3072 and P-384 are larger classical keys, not quantum-resistant ones. "
                + "Use workload_identity_federation (IAM signJwt) instead of SERVICE_ACCOUNT_KEY. "
                + "signJwt does not take an algorithm. Google signs with the service account's managed key, and there is no stronger choice on that API today.");
    }

    /**
     * An RSA warning names only RSA algorithms. Microsoft Entra application certificates accept
     * only RSA, so an ES384 suggestion on that path would be rejected. An EC warning names
     * ES384 only as a larger classical signature when the token endpoint already accepts that curve.
     */
    private static String largerClassicalSignature(PrivateKey privateKey) {
        if (privateKey instanceof ECPrivateKey) {
            return "ES384 with a P-384 key is a larger classical signature when the token endpoint accepts that curve, not a quantum-resistant one. "
                + "Set CLIENT_ASSERTION_ALGORITHM only when the peer accepts that signature.";
        }
        return "PS384 or RS384 with an RSA-3072 key is a larger classical signature, not a quantum-resistant one. "
            + "Microsoft Entra application certificates accept only RSA. "
            + "Set CLIENT_ASSERTION_ALGORITHM to PS384 or RS384 for that path.";
    }

    /**
     * Algorithm and size only. Never the key bytes.
     */
    public static String describePrivateKey(PrivateKey privateKey) {
        if (privateKey instanceof RSAPrivateKey rsaPrivateKey) {
            return "RSA-" + rsaPrivateKey.getModulus().bitLength();
        }
        if (privateKey instanceof ECPrivateKey ecPrivateKey) {
            Integer fieldSize = ecFieldSize(ecPrivateKey);
            if (fieldSize == null) {
                return "EC";
            }
            return "EC-" + fieldSize;
        }
        if (privateKey == null || privateKey.getAlgorithm() == null) {
            return "unspecified";
        }
        return privateKey.getAlgorithm();
    }

    /**
     * RSA-3072 or larger, P-384, or a key whose algorithm name contains ML-DSA. True for an
     * RSA or EC key means a larger classical size, not a quantum-resistant key. RSA and ECDSA
     * are not quantum-resistant at any size. ML-DSA is a post-quantum signature.
     */
    static boolean meetsClassicalBar(PrivateKey privateKey) {
        if (privateKey instanceof RSAPrivateKey rsaPrivateKey) {
            return rsaPrivateKey.getModulus().bitLength() >= RSA_CLASSICAL_BAR_BITS;
        }
        if (privateKey instanceof ECPrivateKey ecPrivateKey) {
            Integer fieldSize = ecFieldSize(ecPrivateKey);
            return fieldSize != null && fieldSize == EC_CLASSICAL_BAR_FIELD_BITS;
        }
        if (privateKey == null || privateKey.getAlgorithm() == null) {
            return false;
        }
        String algorithm = privateKey.getAlgorithm().toUpperCase(Locale.ROOT).replace("-", "");
        return algorithm.contains("MLDSA");
    }

    private static Integer ecFieldSize(ECPrivateKey privateKey) {
        if (privateKey.getParams() == null || privateKey.getParams().getCurve() == null
            || privateKey.getParams().getCurve().getField() == null) {
            return null;
        }
        return privateKey.getParams().getCurve().getField().getFieldSize();
    }

    /**
     * Larger classical hash. True does not mean the algorithm is quantum-resistant.
     */
    static boolean usesLargerClassicalHash(String joseAlg) {
        return switch (joseAlg) {
            case "RS384", "RS512", "PS384", "PS512", "ES384" -> true;
            default -> false;
        };
    }
}
