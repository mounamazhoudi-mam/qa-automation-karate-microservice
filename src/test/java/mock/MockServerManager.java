package mock;

import com.intuit.karate.core.MockServer;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * MockServerManager
 *
 * Lifecycle manager for the Karate in-process mock server.
 * Started once before all component tests, stopped after all complete.
 *
 * Design decisions:
 * - Port 8081 is used for mock server to avoid conflicts with a locally
 *   running real service on 8080.
 * - Port is written to a system property so karate-config.js can pick it up
 *   dynamically — no hard-coded port in test configuration.
 * - MockServer runs in the same JVM: zero network latency, deterministic behavior,
 *   no infrastructure dependency.
 *
 * Usage:
 *   ComponentTestRunner extends this class to inherit the lifecycle hooks.
 */
public class MockServerManager {

    private static final Logger log = LoggerFactory.getLogger(MockServerManager.class);
    private static MockServer mockServer;
    private static int mockPort;

    @BeforeAll
    static void startMockServer() {
        log.info("Starting Karate mock server for component tests...");

        mockServer = MockServer
            .feature("classpath:mock/product-mock-server.feature")
            .http(0) // port 0 = OS assigns a free port automatically (avoids conflicts)
            .build();

        mockPort = mockServer.getPort();

        // Publish port so karate-config.js can read it
        System.setProperty("mock.server.port", String.valueOf(mockPort));

        log.info("Mock server started on port: {}", mockPort);
    }

    @AfterAll
    static void stopMockServer() {
        if (mockServer != null) {
            mockServer.stop();
            log.info("Mock server stopped.");
        }
    }

    public static int getMockPort() {
        return mockPort;
    }
}
