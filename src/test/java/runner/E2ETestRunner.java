package runner;

import com.intuit.karate.junit5.Karate;
import org.junit.jupiter.api.Tag;

/**
 * E2ETestRunner
 *
 * Executes end-to-end business journey tests.
 * Must run sequentially — scenarios share stateful user journeys.
 * Reserved for critical paths on a stable test/staging environment.
 *
 * Run via CLI:
 *   mvn test -Pe2e -Dkarate.env=test
 *
 * Tags:
 *   @e2e — marks full business flow scenarios
 */
@Tag("e2e")
class E2ETestRunner {

    @Karate.Test
    Karate testAll() {
        return Karate.run("classpath:e2e")
                     .relativeTo(getClass())
                     .outputCucumberJson(true)
                     .parallel(1); // E2E tests must run sequentially to preserve journey integrity
    }
}
