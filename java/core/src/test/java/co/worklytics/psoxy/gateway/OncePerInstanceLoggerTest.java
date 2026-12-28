package co.worklytics.psoxy.gateway;

import static org.junit.jupiter.api.Assertions.assertEquals;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.logging.Handler;
import java.util.logging.Level;
import java.util.logging.LogRecord;
import java.util.logging.Logger;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class OncePerInstanceLoggerTest {

    private final OncePerInstanceLogger oncePerInstanceLogger = new OncePerInstanceLogger();
    private Logger logger;
    private Handler handler;
    private final List<String> warnings = new ArrayList<>();

    @BeforeEach
    void setUp() {
        OncePerInstanceLogger.resetForTests();
        warnings.clear();
        logger = Logger.getLogger("co.worklytics.psoxy.gateway.OncePerInstanceLoggerTest");
        handler = new Handler() {
            @Override
            public void publish(LogRecord record) {
                if (record.getLevel().intValue() >= Level.WARNING.intValue()) {
                    warnings.add(record.getMessage());
                }
            }

            @Override
            public void flush() {
            }

            @Override
            public void close() {
            }
        };
        handler.setLevel(Level.ALL);
        logger.setLevel(Level.ALL);
        logger.addHandler(handler);
    }

    @AfterEach
    void tearDown() {
        logger.removeHandler(handler);
        OncePerInstanceLogger.resetForTests();
    }

    @Test
    void warning_logsTheSameMessageOnlyOnce() {
        oncePerInstanceLogger.warning(logger, "same-message");
        oncePerInstanceLogger.warning(logger, "same-message");

        assertEquals(List.of("same-message"), warnings);
    }

    @Test
    void warning_logsADifferentMessage() {
        oncePerInstanceLogger.warning(logger, "first");
        oncePerInstanceLogger.warning(logger, "second");

        assertEquals(List.of("first", "second"), warnings);
    }

    @Test
    void warning_oneLogWhenCalledConcurrently() throws Exception {
        int callers = 32;
        ExecutorService pool = Executors.newFixedThreadPool(8);
        CountDownLatch start = new CountDownLatch(1);
        AtomicInteger published = new AtomicInteger();
        Logger concurrent = Logger.getLogger("co.worklytics.psoxy.gateway.OncePerInstanceLoggerTest.concurrent");
        Handler counting = new Handler() {
            @Override
            public void publish(LogRecord record) {
                published.incrementAndGet();
            }

            @Override
            public void flush() {
            }

            @Override
            public void close() {
            }
        };
        counting.setLevel(Level.ALL);
        concurrent.setLevel(Level.ALL);
        concurrent.addHandler(counting);
        try {
            List<Future<?>> futures = new ArrayList<>();
            for (int i = 0; i < callers; i++) {
                futures.add(pool.submit(() -> {
                    start.await();
                    oncePerInstanceLogger.warning(concurrent, "concurrent-message");
                    return null;
                }));
            }
            start.countDown();
            for (Future<?> future : futures) {
                future.get();
            }
            assertEquals(1, published.get());
        } finally {
            concurrent.removeHandler(counting);
            pool.shutdownNow();
        }
    }

    @Test
    void warning_sharedAcrossInstances() {
        new OncePerInstanceLogger().warning(logger, "shared");
        new OncePerInstanceLogger().warning(logger, "shared");

        assertEquals(List.of("shared"), warnings);
    }
}
