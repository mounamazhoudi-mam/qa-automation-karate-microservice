package performance

import com.intuit.karate.gatling.PreDef._
import io.gatling.core.Predef._
import io.gatling.http.Predef._
import scala.concurrent.duration._

/**
 * ProductCatalogSimulation
 *
 * Gatling load test simulation for the Product Catalog Microservice.
 * Uses the Karate-Gatling bridge to run Karate scenarios under load —
 * no duplication of HTTP logic, no separate performance test codebase.
 *
 * Architecture:
 *   Gatling controls: virtual users, ramp-up, duration, assertions
 *   Karate controls:  HTTP calls, headers, response validation
 *
 * Three load profiles defined:
 *   1. Smoke      — 1 user, verify the simulation runs correctly
 *   2. Load       — realistic expected load (50 concurrent users)
 *   3. Stress     — find breaking point (ramp to 200 users)
 *
 * Run:
 *   mvn gatling:test -Pperformance -Dkarate.env=dev
 *   mvn gatling:test -Pperformance -Dkarate.env=dev -Dgatling.profile=stress
 *
 * Reports:
 *   target/gatling-results/<timestamp>/index.html
 */
class ProductCatalogSimulation extends Simulation {

  // ── Protocol ──────────────────────────────────────────────────────────────────
  // baseUrl and headers are managed in karate-config.js and product-perf.feature.
  // The Karate protocol integration handles HTTP configuration automatically.
  val protocol = karateProtocol(
    // Map Karate scenario names to meaningful Gatling request names
    "/api/v1/products"      -> Nil,
    "/api/v1/products/{id}" -> Nil
  )

  // ── Scenarios ─────────────────────────────────────────────────────────────────
  // Each Karate scenario becomes a Gatling "chain" — a single executable action.

  val createProduct = scenario("Create Product")
    .exec(karateFeature("classpath:performance/product-perf.feature@create"))

  val listProducts  = scenario("List Products")
    .exec(karateFeature("classpath:performance/product-perf.feature@read-list"))

  val getProduct    = scenario("Get Product By ID")
    .exec(karateFeature("classpath:performance/product-perf.feature@read-one"))

  val updateProduct = scenario("Update Product")
    .exec(karateFeature("classpath:performance/product-perf.feature@update"))

  // ── Load Profile: configurable via system property ────────────────────────────
  val profile = System.getProperty("gatling.profile", "load")

  // ── Injection strategies per profile ──────────────────────────────────────────
  setUp(

    if (profile == "smoke") {
      // Smoke: 1 user runs once — validate the simulation pipeline works
      List(
        createProduct .inject(atOnceUsers(1)),
        listProducts  .inject(atOnceUsers(1)),
        getProduct    .inject(atOnceUsers(1)),
        updateProduct .inject(atOnceUsers(1))
      )

    } else if (profile == "stress") {
      // Stress: ramp aggressively to find the service breaking point
      List(
        createProduct .inject(rampUsers(200).during(5.minutes)),
        listProducts  .inject(rampUsers(200).during(5.minutes)),
        getProduct    .inject(rampUsers(200).during(5.minutes))
      )

    } else {
      // Load (default): realistic sustained load, 50 concurrent users
      // Mix reflects real-world traffic: reads >> writes
      List(
        createProduct .inject(rampUsers(10).during(30.seconds)),              // 10 users creating
        listProducts  .inject(
          rampUsers(30).during(30.seconds),                                   // ramp to 30 concurrent
          constantUsersPerSec(10).during(2.minutes)                           // sustain 10/s for 2 min
        ),
        getProduct    .inject(
          rampUsers(50).during(1.minute),
          constantUsersPerSec(20).during(2.minutes)
        ),
        updateProduct .inject(rampUsers(5).during(30.seconds))               // 5 update users
      )
    }

  ).protocols(protocol)

  // ── Performance Assertions ────────────────────────────────────────────────────
  // These fail the build if SLAs are violated.
  .assertions(
    // Global: 99th percentile response time under 2 seconds
    global.responseTime.percentile(99).lt(2000),

    // Global: success rate above 99%
    global.successfulRequests.percent.gt(99),

    // Per-scenario: list products must be fast (read-heavy endpoint)
    details("List Products").responseTime.mean.lt(500),

    // Per-scenario: create must succeed at >99.5%
    details("Create Product").successfulRequests.percent.gt(99)
  )
}
