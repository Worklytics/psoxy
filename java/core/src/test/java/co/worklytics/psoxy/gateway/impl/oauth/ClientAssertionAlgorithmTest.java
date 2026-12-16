package co.worklytics.psoxy.gateway.impl.oauth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.spec.ECGenParameterSpec;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class ClientAssertionAlgorithmTest {

    private static PrivateKey rsa;
    private static PrivateKey p256;
    private static PrivateKey p384;
    private static PrivateKey p521;

    @BeforeAll
    static void keys() throws Exception {
        KeyPairGenerator rsaGenerator = KeyPairGenerator.getInstance("RSA");
        rsaGenerator.initialize(2048);
        rsa = rsaGenerator.generateKeyPair().getPrivate();

        KeyPairGenerator ec = KeyPairGenerator.getInstance("EC");
        ec.initialize(new ECGenParameterSpec("secp256r1"));
        p256 = ec.generateKeyPair().getPrivate();
        ec.initialize(new ECGenParameterSpec("secp384r1"));
        p384 = ec.generateKeyPair().getPrivate();
        ec.initialize(new ECGenParameterSpec("secp521r1"));
        p521 = ec.generateKeyPair().getPrivate();
    }

    @Test
    void detectedFromKey_readsEcCurveAndLeavesRsaAsRs256() {
        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(rsa));
        assertEquals(ClientAssertionAlgorithm.ES256, ClientAssertionAlgorithm.detectedFromKey(p256));
        assertEquals(ClientAssertionAlgorithm.ES384, ClientAssertionAlgorithm.detectedFromKey(p384));
        assertEquals(ClientAssertionAlgorithm.ES512, ClientAssertionAlgorithm.detectedFromKey(p521));
        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(null));
    }

    @Test
    void resolveAlgorithm_envVarOverridesTheKey() {
        ClientCredentialsGrantConfig unset = ClientCredentialsGrantConfig.builder().build();
        assertEquals(ClientAssertionAlgorithm.ES384, unset.resolveAlgorithm(p384));
        assertEquals(ClientAssertionAlgorithm.RS256, unset.resolveAlgorithm(rsa));

        ClientCredentialsGrantConfig explicit = ClientCredentialsGrantConfig.builder()
            .clientAssertionAlgorithm(ClientAssertionAlgorithm.RS384)
            .build();
        assertEquals(ClientAssertionAlgorithm.RS384, explicit.resolveAlgorithm(rsa));
        assertEquals(ClientAssertionAlgorithm.RS384, explicit.resolveAlgorithm(p384));
    }
}
