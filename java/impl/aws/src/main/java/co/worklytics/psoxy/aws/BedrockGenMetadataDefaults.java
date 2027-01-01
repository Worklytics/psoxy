package co.worklytics.psoxy.aws;

/**
 * Shared Bedrock genMetadata inference defaults (deterministic classify / JSON generation).
 */
final class BedrockGenMetadataDefaults {

    /** Default until rule-level or env tuning is added. */
    static final double INFERENCE_TEMPERATURE = 0.0;

    private BedrockGenMetadataDefaults() {
    }
}