package co.worklytics.psoxy.gateway;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.spec.ECGenParameterSpec;
import java.util.Optional;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class QuantumReadinessWarningsTest {

    private static PrivateKey rsa2048;
    private static PrivateKey rsa3072;
    private static PrivateKey p256;
    private static PrivateKey p384;

    @BeforeAll
    static void keys() throws Exception {
        KeyPairGenerator rsa = KeyPairGenerator.getInstance("RSA");
        rsa.initialize(2048);
        rsa2048 = rsa.generateKeyPair().getPrivate();
        rsa.initialize(3072);
        rsa3072 = rsa.generateKeyPair().getPrivate();

        KeyPairGenerator ec = KeyPairGenerator.getInstance("EC");
        ec.initialize(new ECGenParameterSpec("secp256r1"));
        p256 = ec.generateKeyPair().getPrivate();
        ec.initialize(new ECGenParameterSpec("secp384r1"));
        p384 = ec.generateKeyPair().getPrivate();
    }

    @Test
    void describePrivateKey_reportsSizeWithoutKeyBytes() {
        assertEquals("RSA-2048", QuantumReadinessWarnings.describePrivateKey(rsa2048));
        assertEquals("RSA-3072", QuantumReadinessWarnings.describePrivateKey(rsa3072));
        assertEquals("EC-256", QuantumReadinessWarnings.describePrivateKey(p256));
        assertEquals("EC-384", QuantumReadinessWarnings.describePrivateKey(p384));
    }

    @Test
    void clientAssertion_rs256AndSmallRsaWarns() {
        Optional<String> message = QuantumReadinessWarnings.clientAssertion("RS256", rsa2048, false);

        assertTrue(message.isPresent());
        assertTrue(message.get().contains("RS256"));
        assertTrue(message.get().contains("RSA-2048"));
        assertTrue(message.get().contains("not quantum-resistant"));
        assertTrue(message.get().contains("CLIENT_ASSERTION_ALGORITHM"));
        assertTrue(message.get().contains("accept only RSA"));
        assertFalse(message.get().contains("ES384"));
        assertFalse(message.get().contains("BEGIN"));
    }

    @Test
    void clientAssertion_ps384AndRsa3072DoesNotWarn() {
        assertTrue(QuantumReadinessWarnings.clientAssertion("PS384", rsa3072, false).isEmpty());
        assertTrue(QuantumReadinessWarnings.clientAssertion("ES384", p384, false).isEmpty());
    }

    @Test
    void clientAssertion_rs256StillWarnsWhenTheRsaKeyIs3072() {
        Optional<String> message = QuantumReadinessWarnings.clientAssertion("RS256", rsa3072, false);

        assertTrue(message.isPresent());
        assertTrue(message.get().contains("RS256"));
        assertTrue(message.get().contains("RSA-3072"));
        assertFalse(message.get().contains("ES384"));
    }

    @Test
    void clientAssertion_ecWarningNamesEs384Only() {
        Optional<String> message = QuantumReadinessWarnings.clientAssertion("ES256", p256, false);

        assertTrue(message.isPresent());
        assertTrue(message.get().contains("ES384"));
        assertFalse(message.get().contains("accept only RSA"));
    }

    @Test
    void clientAssertion_githubDoesNotWarn() {
        assertTrue(QuantumReadinessWarnings.clientAssertion("RS256", rsa2048, true).isEmpty());
        assertTrue(QuantumReadinessWarnings.clientAssertion("RS256", rsa3072, true).isEmpty());
    }

    @Test
    void gcpDownloadedKey_warnsBelowTheBarOnly() {
        Optional<String> small = QuantumReadinessWarnings.gcpDownloadedServiceAccountKey(rsa2048);
        assertTrue(small.isPresent());
        assertTrue(small.get().contains("RSA-2048"));
        assertTrue(small.get().contains("workload_identity_federation"));
        assertTrue(small.get().contains("not quantum-resistant"));

        assertTrue(QuantumReadinessWarnings.gcpDownloadedServiceAccountKey(p256).isPresent());
        assertTrue(QuantumReadinessWarnings.gcpDownloadedServiceAccountKey(rsa3072).isEmpty());
        assertTrue(QuantumReadinessWarnings.gcpDownloadedServiceAccountKey(p384).isEmpty());
    }
}
