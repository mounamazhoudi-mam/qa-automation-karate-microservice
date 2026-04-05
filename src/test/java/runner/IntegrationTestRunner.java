package runner;

import com.intuit.karate.junit5.Karate;
import org.junit.jupiter.api.Tag;

/**
 * IntegrationTestRunner
 *
 * Executes integration tests against a real running environment.
 * Requires a deployed service — no mocks.
 *
 * Run via CLI:
 *   mvn test -Pintegration -Dkarate.env=dev
 *   mvn test -Pintegration -Dkarate.env=test
 *
 * Tags:
 *   @integration — marks real-service, no-mock scenarios
 */
@Tag("integration")
class IntegrationTestRunner {

    @Karate.Test
    Karate testAll() {
        return Karate.run("classpath:integration")
                     .relativeTo(getClass())
                     .outputCucumberJson(true)
                     .parallel(2); // Reduced parallelism to avoid race conditions on shared state
    }
}
