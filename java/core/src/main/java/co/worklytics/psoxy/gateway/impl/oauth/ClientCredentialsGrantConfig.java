package co.worklytics.psoxy.gateway.impl.oauth;

import java.security.PrivateKey;
import java.util.Optional;
import co.worklytics.psoxy.gateway.ConfigService;
import lombok.Builder;
import lombok.Value;

@Value
@Builder
public class ClientCredentialsGrantConfig {

    public static ClientCredentialsGrantConfig fromConfigService(ConfigService configService) {
        ClientCredentialsGrantConfigBuilder builder = ClientCredentialsGrantConfig.builder();
        configService.getConfigPropertyAsOptional(ClientCredentialsGrantTokenRequestBuilder.ConfigProperty.TOKEN_SCOPE)
            .ifPresent(builder::tokenScope);
        configService.getConfigPropertyAsOptional(ClientCredentialsGrantTokenRequestBuilder.ConfigProperty.CREDENTIALS_FLOW)
            .flatMap(ClientCredentialsGrantTokenRequestBuilder.CredentialFlowType::parse)
            .ifPresent(builder::credentialsFlow);
        configService.getConfigPropertyAsOptional(ClientCredentialsGrantTokenRequestBuilder.ConfigProperty.CLIENT_ASSERTION_ALGORITHM)
            .map(ClientAssertionAlgorithm::parse)
            .ifPresent(builder::clientAssertionAlgorithm);
        return builder.build();
    }

    String tokenScope;
    ClientCredentialsGrantTokenRequestBuilder.CredentialFlowType credentialsFlow;
    ClientAssertionAlgorithm clientAssertionAlgorithm;

    public Optional<String> getTokenScope() {
        return Optional.ofNullable(tokenScope);
    }

    public Optional<ClientCredentialsGrantTokenRequestBuilder.CredentialFlowType> getCredentialsFlow() {
        return Optional.ofNullable(credentialsFlow);
    }

    /**
     * {@code CLIENT_ASSERTION_ALGORITHM} when set. When it is unset, an EC key's curve selects
     * {@code ES256}, {@code ES384}, or {@code ES512}. An RSA key, and any key whose curve is
     * not one of those, stays {@link ClientAssertionAlgorithm#RS256}. The certificate signature
     * algorithm is not read.
     */
    public ClientAssertionAlgorithm resolveAlgorithm(PrivateKey privateKey) {
        if (clientAssertionAlgorithm != null) {
            return clientAssertionAlgorithm;
        }
        return ClientAssertionAlgorithm.detectedFromKey(privateKey);
    }
}
