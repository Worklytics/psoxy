package com.avaulta.gateway.tokens.impl;

import com.avaulta.gateway.pseudonyms.impl.TestUtils;
import com.avaulta.gateway.tokens.DeterministicTokenizationStrategy;
import com.avaulta.gateway.tokens.ReversibleTokenizationStrategy;
import com.avaulta.gateway.tokens.Token;
import lombok.SneakyThrows;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;

import java.security.SecureRandom;
import java.util.Arrays;
import java.util.Base64;
import java.util.function.Function;
import java.util.stream.Stream;
import javax.crypto.spec.SecretKeySpec;

import static org.junit.jupiter.api.Assertions.*;

class AESReversibleTokenizationStrategyTest {

    static DeterministicTokenizationStrategy deterministicTokenizationStrategy;

    @SneakyThrows
    @BeforeEach
    void setUp() {
        deterministicTokenizationStrategy = new Sha256DeterministicTokenizationStrategy("salt");
    }

    static Stream<Arguments> getStrategies() {
        deterministicTokenizationStrategy = new Sha256DeterministicTokenizationStrategy("salt");
        return Stream.of(
            Arguments.of(
                AESReversibleTokenizationStrategy.builder()
                    .cipherSuite(AESReversibleTokenizationStrategy.GCM)
                    .key(TestUtils.testKey())
                    .deterministicTokenizationStrategy(deterministicTokenizationStrategy)
                    .build()
            ),
            Arguments.of(
                AESReversibleTokenizationStrategy.builder()
                    .cipherSuite(AESReversibleTokenizationStrategy.CBC)
                .key(TestUtils.testKey())
                .deterministicTokenizationStrategy(deterministicTokenizationStrategy)
                .build()
            )
        );
    }

    @Test
    void passwordDerivesAes256AndMatchesLegacyPath() {
        String password = "0123456789abcdef0123456789abcdef";
        SecretKeySpec fromPassword = AESReversibleTokenizationStrategy.aesKeyFromPassword(password, "salt");
        SecretKeySpec fromConfigured = AESReversibleTokenizationStrategy.aesKeyFromConfiguredSecret(password, "salt");

        assertEquals("AES", fromPassword.getAlgorithm());
        assertEquals(32, fromPassword.getEncoded().length);
        assertArrayEquals(fromPassword.getEncoded(), fromConfigured.getEncoded());
    }

    @Test
    void rawAes256KeyIsUsedDirectly() {
        byte[] raw = new byte[32];
        new SecureRandom().nextBytes(raw);
        String configured = "aes256:" + Base64.getEncoder().encodeToString(raw);

        SecretKeySpec key = AESReversibleTokenizationStrategy.aesKeyFromConfiguredSecret(configured, "salt");

        assertArrayEquals(raw, key.getEncoded());
        assertFalse(Arrays.equals(raw,
            AESReversibleTokenizationStrategy.aesKeyFromPassword(configured, "salt").getEncoded()));
    }

    @Test
    void legacyPasswordThatStartsWithRawPrefixStaysOnPasswordPath() {
        String password = "aes256:0123456789abcdefghijklmno";
        assertEquals(32, password.length());

        SecretKeySpec fromPassword = AESReversibleTokenizationStrategy.aesKeyFromPassword(password, "salt");
        SecretKeySpec fromConfigured = AESReversibleTokenizationStrategy.aesKeyFromConfiguredSecret(password, "salt");

        assertArrayEquals(fromPassword.getEncoded(), fromConfigured.getEncoded());
    }

    @MethodSource("getStrategies")
    @ParameterizedTest
    void roundtrip(ReversibleTokenizationStrategy reversibleTokenizationStrategy) {

        byte[] pseudonym = reversibleTokenizationStrategy.getReversibleToken("blah", Function.identity());
        assertNotEquals("blah".getBytes(), pseudonym);

        //something else shouldn't match
        byte[] pseudonym2 = reversibleTokenizationStrategy.getReversibleToken("blah2", Function.identity());
        assertNotEquals(pseudonym2, pseudonym);

        String decrypted = reversibleTokenizationStrategy.getOriginalDatum(pseudonym);
        assertEquals("blah", decrypted);
    }
    @MethodSource("getStrategies")
    @ParameterizedTest
    void pseudonymAsKeyPrefix(ReversibleTokenizationStrategy reversibleTokenizationStrategy) {

        byte[] keyed = reversibleTokenizationStrategy.getReversibleToken("blah", Function.identity());
        byte[] pseudonym = deterministicTokenizationStrategy.getToken("blah", Function.identity());

        assertTrue(Arrays.equals(Arrays.copyOfRange(keyed, 0, pseudonym.length), pseudonym),
            "pseudonym is prefix of keyed");
    }

    @MethodSource("getStrategies")
    @ParameterizedTest
    void tokenHashesMatch(ReversibleTokenizationStrategy reversibleTokenizationStrategy) {
        Token reversible = Token.builder()
            .reversible(reversibleTokenizationStrategy.getReversibleToken("blahasdfasdf", Function.identity()))
            .build();
        Token deterministic = Token.builder()
            .hash(deterministicTokenizationStrategy.getToken("blahasdfasdf", Function.identity()))
            .build();

        Base64.Encoder encoder = Base64.getUrlEncoder().withoutPadding();

        assertEquals(new String(encoder.encode(reversible.getHash())),
            new String(encoder.encode(deterministic.getHash())));
    }
}
