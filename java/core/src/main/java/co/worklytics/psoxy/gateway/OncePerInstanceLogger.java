package co.worklytics.psoxy.gateway;

import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.logging.Logger;
import javax.inject.Inject;
import com.google.common.annotations.VisibleForTesting;
import lombok.NoArgsConstructor;

/**
 * Logs a warning the first time this process sees that message.
 *
 * <p>The set of messages already logged is static process memory, so every injected instance
 * shares it. A new Lambda or Cloud Function instance logs again after a cold start. The same
 * message is not logged again on this instance, including across later requests.
 * {@link ConcurrentHashMap#newKeySet()} makes the check thread-safe when concurrent requests
 * log together. {@code java.util.logging} has no once-per-message level or property. A
 * {@link java.util.logging.Filter} on the class logger would also drop unrelated warnings.
 */
@NoArgsConstructor(onConstructor_ = @Inject)
public class OncePerInstanceLogger {

    private static final Set<String> LOGGED = ConcurrentHashMap.newKeySet();

    /**
     * Logs {@code message} at warning the first time this process sees it.
     */
    public void warning(Logger logger, String message) {
        if (LOGGED.add(message)) {
            logger.warning(message);
        }
    }

    @VisibleForTesting
    public static void resetForTests() {
        LOGGED.clear();
    }
}
