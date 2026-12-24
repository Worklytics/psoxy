package co.worklytics.psoxy.rules.grokbuild;

import co.worklytics.psoxy.rules.RESTRules;
import co.worklytics.psoxy.rules.Rules2;
import com.google.common.collect.ImmutableMap;

import java.util.Map;

/**
 * Prebuilt sanitization rules for Grok Build (formerly Cursor) responses; the connector ID stays `cursor`
 */
public class PrebuiltSanitizerRules {


    static final RESTRules GROK_BUILD = Rules2.load("sources/cursor/cursor.yaml");

    static public final Map<String, RESTRules> GROK_BUILD_DEFAULT_RULES_MAP =
        ImmutableMap.<String, RESTRules>builder()
            .put("cursor", GROK_BUILD)
            .build();
}
