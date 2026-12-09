package com.avaulta.gateway.tokens.impl;

import java.nio.charset.StandardCharsets;
import java.security.InvalidAlgorithmParameterException;
import java.security.InvalidKeyException;
import java.security.spec.AlgorithmParameterSpec;
import java.security.spec.KeySpec;
import java.util.Arrays;
import java.util.Base64;
import java.util.function.Function;
import javax.crypto.BadPaddingException;
import javax.crypto.Cipher;
import javax.crypto.IllegalBlockSizeException;
import javax.crypto.SecretKey;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.IvParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;
import com.avaulta.gateway.tokens.DeterministicTokenizationStrategy;
import com.avaulta.gateway.tokens.ReversibleTokenizationStrategy;
import lombok.Builder;
import lombok.Getter;
import lombok.NonNull;
import lombok.RequiredArgsConstructor;
import lombok.SneakyThrows;
import lombok.Value;

@Builder
@RequiredArgsConstructor
public class AESReversibleTokenizationStrategy implements ReversibleTokenizationStrategy {

    private static final int GCM_IV_LENGTH = 12;
    private static final int GCM_TAG_LENGTH = 16;
    private static final int AES_256_KEY_BYTES = 32;
    private static final String RAW_AES_256_PREFIX = "aes256:";

    public static CipherSuite GCM = GenericCipherSuite.builder()
        .cipher("AES/GCM/NoPadding")
        .parameterSpecGenerator( (byte[] deterministicPseudonym) ->
            new GCMParameterSpec(GCM_TAG_LENGTH*8, Arrays.copyOfRange(deterministicPseudonym, 0, GCM_IV_LENGTH)))
        .build();

    static final int CIPHER_BLOCK_SIZE_BYTES = 16; //128-bits; AES uses 128-bit blocks, regardless of key-length


    public static CipherSuite CBC = GenericCipherSuite.builder()
        .cipher("AES/CBC/PKCS5Padding")
        .parameterSpecGenerator((byte[] deterministicPseudonym) ->
            new IvParameterSpec(Arrays.copyOfRange(deterministicPseudonym, 0, CIPHER_BLOCK_SIZE_BYTES)))

        .build();

    interface CipherSuite {

        String getCipher();

        Function<byte[], AlgorithmParameterSpec> getParameterSpecGenerator();
    }

    /**
     * AES-256 key from a configured secret.
     *
     * A value that starts with {@code aes256:} and continues with the standard Base64 encoding of
     * exactly 32 bytes is that key, used directly. Any other value, including a legacy 32-character
     * password, is stretched with PBKDF2-HMAC-SHA256 to 256 bits. The password path is unchanged,
     * so ciphertext produced with a stored password still decrypts.
     */
    public static SecretKeySpec aesKeyFromConfiguredSecret(String configured, String salt) {
        if (configured.startsWith(RAW_AES_256_PREFIX)) {
            SecretKeySpec raw = tryRawAes256Key(configured.substring(RAW_AES_256_PREFIX.length()));
            if (raw != null) {
                return raw;
            }
        }
        return aesKeyFromPassword(configured, salt);
    }

    /**
     * 256-bit AES key from a password. PBKDF2-HMAC-SHA256, 65536 iterations, 256-bit output.
     * The derived key has full 256-bit strength when {@code password} has at least 256 bits of entropy.
     */
    @SneakyThrows
    public static SecretKeySpec aesKeyFromPassword(String password, String salt) {
        SecretKeyFactory factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256");
        KeySpec spec = new PBEKeySpec(password.toCharArray(), salt.getBytes(), 65536, 256);
        SecretKey tmp = factory.generateSecret(spec);
        return new SecretKeySpec(tmp.getEncoded(), "AES");
    }

    /**
     * @return the AES-256 key, or null when {@code base64Key} is not standard Base64 of 32 bytes
     */
    static SecretKeySpec tryRawAes256Key(String base64Key) {
        try {
            byte[] key = Base64.getDecoder().decode(base64Key);
            if (key.length != AES_256_KEY_BYTES) {
                return null;
            }
            return new SecretKeySpec(key, "AES");
        } catch (IllegalArgumentException e) {
            return null;
        }
    }


    @Builder
    @Value
    static class GenericCipherSuite implements CipherSuite {

        private String cipher;

        final Function<byte[], AlgorithmParameterSpec> parameterSpecGenerator;
    }

    final CipherSuite cipherSuite;

    @Getter
    final DeterministicTokenizationStrategy deterministicTokenizationStrategy;

    @Getter
    final SecretKeySpec key;

    @SneakyThrows
    Cipher getCipherInstance() {
        return Cipher.getInstance(cipherSuite.getCipher());
    }

    //64-bytes
    @SneakyThrows
    @Override
    public byte[] getReversibleToken(@NonNull String identifier, Function<String, String> canonicalization) {
        if (getKey() == null) {
            throw new IllegalStateException("No key set on AESReversibleTokenizationStrategy");
        }

        Cipher cipher = getCipherInstance();

        byte[] deterministicPseudonym = deterministicTokenizationStrategy.getToken(identifier, canonicalization);

        cipher.init(Cipher.ENCRYPT_MODE, getKey(), cipherSuite.getParameterSpecGenerator().apply(deterministicPseudonym));
        byte[] ciphertext = cipher.doFinal(identifier.getBytes(StandardCharsets.UTF_8));

        return arrayConcat(deterministicPseudonym, ciphertext);
    }

    //q: is there not a lib method for this??
    byte[] arrayConcat(byte[] a, byte[] b) {
        byte[] result = new byte[a.length + b.length];
        System.arraycopy(a, 0, result, 0, a.length);
        System.arraycopy(b, 0, result, a.length, b.length);
        return result;
    }

    @Override
    public String getOriginalDatum(@NonNull byte[] reversibleToken) throws ReversibleTokenizationStrategy.InvalidTokenException {
        if (getKey() == null) {
            throw new IllegalStateException("No key set on AESReversibleTokenizationStrategy");
        }

        byte[] cryptoText = Arrays.copyOfRange(reversibleToken, deterministicTokenizationStrategy.getTokenLength(), reversibleToken.length);

        Cipher cipher = getCipherInstance();

        try {
            cipher.init(Cipher.DECRYPT_MODE, getKey(), cipherSuite.getParameterSpecGenerator().apply(reversibleToken));

            byte[] plain = cipher.doFinal(cryptoText);
            return new String(plain, StandardCharsets.UTF_8);
        } catch (InvalidKeyException e) {
            throw new RuntimeException("Invalid encryption key configuration", e);
        } catch (InvalidAlgorithmParameterException e) {
            throw new InvalidTokenException("Failed to decrypt token; some algorithm parameter, such as iv, is wrong", e);
        } catch (BadPaddingException e) {
            throw new InvalidTokenException("Failed to decrypt token; token appears to be corrupted or invalid, due to mismatch between token's padding and the padding expected by the cipher mode", e);
        } catch (IllegalBlockSizeException e) {
            throw new InvalidTokenException("Failed to decrypt token; token appears to be corrupted or invalid, as block size seems to differ from expected", e);
        } catch (RuntimeException e) {
            throw new InvalidTokenException("Failed to decrypt token; most likely because encryption key has been rotated", e);
        }
    }

    @Override
    public String toString() {
        return "AESReversiblePseudonymStrategy(" + cipherSuite.getCipher() + ")";
    }

}
