package runner;

import com.intuit.karate.junit5.Karate;
import mock.MockServerManager;
import org.junit.jupiter.api.Tag;

/**
 * ComponentTestRunner
 *
 * Extends MockServerManager to inherit @BeforeAll/@AfterAll lifecycle hooks.
 * The Karate mock server starts before any scenario runs and stops after all complete.
 *
 * The mock server port is published to System properties in MockServerManager.
 * karate-config.js reads it via karate.properties['mock.server.port'] and overrides
 * baseUrl to point to the in-process server when useMocks=true.
 *
 * Run:
 *   mvn test -Pcomponent -Dkarate.env=local
 */
@Tag("component")
class ComponentTestRunner extends MockServerManager {

    @Karate.Test
    Karate testAll() {
        return Karate.run("classpath:component", "classpath:security")
                     .relativeTo(getClass())
                     .outputCucumberJson(true)
                     .parallel(4);
    }
}
