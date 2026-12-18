package co.worklytics.psoxy.gateway.impl.oauth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import java.nio.charset.StandardCharsets;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.Security;
import java.security.Signature;
import java.security.interfaces.ECPrivateKey;
import java.security.spec.ECGenParameterSpec;
import java.security.spec.ECParameterSpec;
import java.security.spec.MGF1ParameterSpec;
import java.security.spec.PSSParameterSpec;
import com.google.api.client.json.gson.GsonFactory;
import com.google.api.client.json.webtoken.JsonWebSignature;
import com.google.api.client.json.webtoken.JsonWebToken;
import com.google.api.client.util.Base64;
import org.bouncycastle.jce.provider.BouncyCastleProvider;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class ClientAssertionAlgorithmTest {

    private static KeyPair rsa;
    private static KeyPair p256;
    private static KeyPair p384;
    private static KeyPair p521;
    private static PrivateKey secp256k1;
    private static PrivateKey bcP384;

    @BeforeAll
    static void keys() throws Exception {
        KeyPairGenerator rsaGenerator = KeyPairGenerator.getInstance("RSA");
        rsaGenerator.initialize(2048);
        rsa = rsaGenerator.generateKeyPair();

        KeyPairGenerator ec = KeyPairGenerator.getInstance("EC");
        ec.initialize(new ECGenParameterSpec("secp256r1"));
        p256 = ec.generateKeyPair();
        ec.initialize(new ECGenParameterSpec("secp384r1"));
        p384 = ec.generateKeyPair();
        ec.initialize(new ECGenParameterSpec("secp521r1"));
        p521 = ec.generateKeyPair();
        if (Security.getProvider(BouncyCastleProvider.PROVIDER_NAME) == null) {
            Security.addProvider(new BouncyCastleProvider());
        }
        KeyPairGenerator otherCurve = KeyPairGenerator.getInstance("EC", BouncyCastleProvider.PROVIDER_NAME);
        otherCurve.initialize(new ECGenParameterSpec("secp256k1"));
        secp256k1 = otherCurve.generateKeyPair().getPrivate();
        otherCurve.initialize(new ECGenParameterSpec("secp384r1"));
        bcP384 = otherCurve.generateKeyPair().getPrivate();
    }

    @Test
    void detectedFromKey_readsNamedCurveAndLeavesOtherKeysAsRs256() {
        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(rsa.getPrivate()));
        assertEquals(ClientAssertionAlgorithm.ES256, ClientAssertionAlgorithm.detectedFromKey(p256.getPrivate()));
        assertEquals(ClientAssertionAlgorithm.ES384, ClientAssertionAlgorithm.detectedFromKey(p384.getPrivate()));
        assertEquals(ClientAssertionAlgorithm.ES384, ClientAssertionAlgorithm.detectedFromKey(bcP384));
        assertEquals(ClientAssertionAlgorithm.ES512, ClientAssertionAlgorithm.detectedFromKey(p521.getPrivate()));
        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(secp256k1));
        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(null));
    }

    @Test
    void keyMismatch_requiresTheNamedCurve() {
        assertNull(ClientAssertionAlgorithm.ES384.keyMismatch(p384.getPrivate()));
        assertTrue(ClientAssertionAlgorithm.ES256.keyMismatch(p384.getPrivate()).contains("P-256"));
        assertTrue(ClientAssertionAlgorithm.ES384.keyMismatch(secp256k1).contains("P-384"));
    }

    @Test
    void keyMismatch_missingCurveDoesNotThrow() {
        ECPrivateKey missingParams = mock(ECPrivateKey.class);
        when(missingParams.getParams()).thenReturn(null);
        when(missingParams.getAlgorithm()).thenReturn("EC");

        ECPrivateKey missingCurve = mock(ECPrivateKey.class);
        ECParameterSpec params = mock(ECParameterSpec.class);
        when(missingCurve.getParams()).thenReturn(params);
        when(params.getCurve()).thenReturn(null);
        when(missingCurve.getAlgorithm()).thenReturn("EC");

        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(missingParams));
        assertEquals(ClientAssertionAlgorithm.RS256, ClientAssertionAlgorithm.detectedFromKey(missingCurve));
        assertNotNull(ClientAssertionAlgorithm.ES384.keyMismatch(missingParams));
        assertNotNull(ClientAssertionAlgorithm.ES384.keyMismatch(missingCurve));
    }

    @Test
    void sign_es384UsesFixedWidthP1363() throws Exception {
        JsonWebSignature.Header header = new JsonWebSignature.Header();
        header.setAlgorithm("ES384");
        JsonWebToken.Payload payload = new JsonWebToken.Payload();
        payload.setIssuer("client");

        String jwt = ClientAssertionAlgorithm.ES384.sign(
            p384.getPrivate(), GsonFactory.getDefaultInstance(), header, payload);
        String[] parts = jwt.split("\\.");
        byte[] signature = Base64.decodeBase64(parts[2]);
        assertEquals(96, signature.length);

        Signature verifier = Signature.getInstance("SHA384withECDSAinP1363Format", "SunEC");
        verifier.initVerify(p384.getPublic());
        verifier.update((parts[0] + "." + parts[1]).getBytes(StandardCharsets.UTF_8));
        assertTrue(verifier.verify(signature));
    }

    @Test
    void sign_roundTripsTheOtherAlgorithms() throws Exception {
        verifyRsa(ClientAssertionAlgorithm.RS384, "SHA384withRSA", null);
        verifyRsa(ClientAssertionAlgorithm.RS512, "SHA512withRSA", null);
        verifyRsa(ClientAssertionAlgorithm.PS384, "RSASSA-PSS", new PSSParameterSpec(
            "SHA-384", "MGF1", MGF1ParameterSpec.SHA384, 48, PSSParameterSpec.TRAILER_FIELD_BC));
        verifyEc(ClientAssertionAlgorithm.ES256, p256, "SHA256withECDSAinP1363Format", 64);
        verifyEc(ClientAssertionAlgorithm.ES512, p521, "SHA512withECDSAinP1363Format", 132);
    }

    private static void verifyRsa(ClientAssertionAlgorithm algorithm, String jcaName,
                                  PSSParameterSpec pss) throws Exception {
        String jwt = sign(algorithm, rsa.getPrivate());
        String[] parts = jwt.split("\\.");
        Signature verifier = Signature.getInstance(jcaName);
        if (pss != null) {
            verifier.setParameter(pss);
        }
        verifier.initVerify(rsa.getPublic());
        verifier.update((parts[0] + "." + parts[1]).getBytes(StandardCharsets.UTF_8));
        assertTrue(verifier.verify(Base64.decodeBase64(parts[2])));
    }

    private static void verifyEc(ClientAssertionAlgorithm algorithm, KeyPair keyPair, String jcaName,
                                 int signatureLength) throws Exception {
        String jwt = sign(algorithm, keyPair.getPrivate());
        String[] parts = jwt.split("\\.");
        byte[] signature = Base64.decodeBase64(parts[2]);
        assertEquals(signatureLength, signature.length);
        Signature verifier = Signature.getInstance(jcaName, "SunEC");
        verifier.initVerify(keyPair.getPublic());
        verifier.update((parts[0] + "." + parts[1]).getBytes(StandardCharsets.UTF_8));
        assertTrue(verifier.verify(signature));
    }

    private static String sign(ClientAssertionAlgorithm algorithm, PrivateKey privateKey) throws Exception {
        JsonWebSignature.Header header = new JsonWebSignature.Header();
        header.setAlgorithm(algorithm.getJoseName());
        JsonWebToken.Payload payload = new JsonWebToken.Payload();
        payload.setIssuer("client");
        return algorithm.sign(privateKey, GsonFactory.getDefaultInstance(), header, payload);
    }

    @Test
    void resolveAlgorithm_envVarOverridesTheKey() {
        ClientCredentialsGrantConfig unset = ClientCredentialsGrantConfig.builder().build();
        assertEquals(ClientAssertionAlgorithm.ES384, unset.resolveAlgorithm(p384.getPrivate()));
        assertEquals(ClientAssertionAlgorithm.RS256, unset.resolveAlgorithm(rsa.getPrivate()));

        ClientCredentialsGrantConfig explicit = ClientCredentialsGrantConfig.builder()
            .clientAssertionAlgorithm(ClientAssertionAlgorithm.RS384)
            .build();
        assertEquals(ClientAssertionAlgorithm.RS384, explicit.resolveAlgorithm(rsa.getPrivate()));
        assertEquals(ClientAssertionAlgorithm.RS384, explicit.resolveAlgorithm(p384.getPrivate()));
    }
}
