package co.worklytics.psoxy.gateway.impl.oauth;

import co.worklytics.psoxy.gateway.ConfigService;
import java.util.Optional;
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
     * {@code CLIENT_ASSERTION_ALGORITHM}, or {@link ClientAssertionAlgorithm#RS256} when unset.
     */
    public ClientAssertionAlgorithm algorithmOrDefault() {
        if (clientAssertionAlgorithm == null) {
            return ClientAssertionAlgorithm.RS256;
        }
        return clientAssertionAlgorithm;
    }
}
