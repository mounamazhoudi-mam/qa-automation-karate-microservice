# How I Structure Karate Tests for Microservices — A 3-Layer Strategy

*By Mouna Mazhoudi — Senior QA Automation Engineer / Test Lead*

---

Most API automation projects I've inherited start the same way: a flat folder
of feature files, no clear ownership between test layers, mocks and real service
calls mixed in the same suite, and a CI pipeline that runs everything at once
and fails for three different reasons simultaneously.

This article explains how I structure Karate-based test automation for REST
microservices in production teams — the architecture I use, why each decision
exists, and what I've learned from getting it wrong first.

Everything described here is implemented in an open-source repository you can
clone and run today:
👉 github.com/YOUR_USERNAME/qa-automation-karate-microservice

---

## Why Karate?

Before we get into structure, let me address the first question I get from every
new team: *why Karate instead of RestAssured?*

Both are solid frameworks. I use both in practice. But Karate wins for API-first
teams for three reasons:

**1. No glue code.**
In RestAssured you write Java. The test intent — *"call this endpoint, check this field"*
— is buried inside method chains. In Karate, the intent is the code. A non-technical
tester, a product owner, or a developer joining from another team can read a Karate
scenario and understand exactly what it does.

**2. The full lifecycle in one syntax.**
Karate handles HTTP calls, response assertions, JSON Schema matching, data-driven
testing, mocking, and performance testing (via Gatling) — all from `.feature` files,
all in the same DSL. There is no gap between "what QA writes" and "what runs in CI".

**3. Parallel execution is built in.**
`Karate.run(...).parallel(4)` — that's the full configuration. No thread management,
no test ordering complexity. This matters when you have 500+ scenarios and a 30-minute
pipeline budget.

---

## The Core Problem: One Suite to Rule Them All

The most common mistake I see in API automation is treating all tests the same.
Everything goes into one folder. Everything runs against the same environment.
Everything fails together.

This creates three problems:

**Slow feedback.** A developer waiting 20 minutes for integration tests to run
against a dev environment after every commit will stop running tests locally.

**Noisy failures.** When a real service is down, 100 integration tests fail.
Developers can't tell if their change broke something or the environment is flaky.

**No ownership clarity.** Is this test validating the API contract or the database
persistence? Is this a business rule or an integration concern? Without a structure,
nobody knows.

The solution is to separate tests into distinct layers, each with its own purpose,
speed, and trigger.

---

## The 3-Layer Strategy

```
        ▲
        │  E2E             ← Business journeys. Nightly. Manual before release.
        │  ─────────────
        │  Integration     ← Real service, real data. Post-deploy to dev.
        │  ─────────────
        │  Component       ← Contract + logic. Every commit. Mock server.
        ▼
      speed
```

Each layer answers a different question:

| Layer | Question | When | Mocks? |
|---|---|---|---|
| Component | Does the API contract hold? | Every commit | Yes |
| Integration | Does data persist correctly? | Post-deploy | No |
| E2E | Does the business flow work? | Nightly | No |

Let me explain each layer in detail.

---

## Layer 1 — Component Tests

Component tests validate **your service in isolation**. No database. No external services.
No authentication server. No network calls.

This is where most teams underinvest, because it feels like "not real testing".
It is real testing — it's just cheap, fast real testing.

**What I test at this layer:**

- API contract: request/response schema, field names, types, required fields
- Business rules: price must be > 0, category must be from an allowed list, ID is immutable
- HTTP semantics: 201 vs 200 on create, 204 on delete, Location header on POST
- Auth rejection: no token → 401, invalid token → 401, wrong scope → 403

**How I achieve isolation — the Karate mock server:**

I run an in-process HTTP server using Karate's `MockServer`. It starts in the same
JVM as the tests, intercepts all HTTP calls, and returns configured responses.
There is no network. The "server" is a Karate feature file.

```java
// MockServerManager.java
@BeforeAll
static void startMockServer() {
    mockServer = MockServer
        .feature("classpath:mock/product-mock-server.feature")
        .http(0)  // OS assigns a free port
        .build();

    // Publish port so karate-config.js redirects traffic here
    System.setProperty("mock.server.port", String.valueOf(mockServer.getPort()));
}
```

The mock server feature simulates the full product catalog service — CRUD operations,
validation logic, auth checks, error responses — all in Karate DSL.

**What this gives you:**
The full component suite runs in under 30 seconds. On a laptop. With no infrastructure.
A developer can run it before committing. CI runs it on every PR in parallel with other checks.

---

## Layer 2 — Integration Tests

Integration tests validate that **your service works correctly with its real dependencies**:
the actual database, the actual auth server, the actual downstream services.

**The critical rule: each test owns its data.**

Every integration scenario creates what it needs, runs its assertions, and deletes
the data afterwards. Tests are order-independent. There is no shared state between scenarios.

```gherkin
Scenario: [INT] Retrieve product after creation — data persisted correctly

  # Create
  Given url productsUrl
  And   request payload
  When  method POST
  Then  status 201
  * def createdId = response.id

  # Assert persistence
  Given url productsUrl + '/' + createdId
  When  method GET
  Then  status 200
  * match response.name  == payload.name
  * match response.price == payload.price

  # Cleanup
  Given url productsUrl + '/' + createdId
  When  method DELETE
  Then  status 204
```

**Parallel-safe test data:**

When running with `parallel(2)`, two scenarios can be creating products simultaneously.
If the API enforces name uniqueness, they collide. I solve this with a `uniqueSuffix()`
function defined in `karate-config.js`:

```javascript
config.uniqueSuffix = function() {
  return '_' + java.lang.System.currentTimeMillis()
       + '_' + Math.floor(Math.random() * 9000 + 1000);
};
```

Every test data name includes this suffix. Two parallel runs, zero collisions.

**Cleanup that doesn't lie:**

The cleanup step accepts both `204` (deleted) and `404` (already gone). If a test
fails mid-scenario, cleanup runs anyway and doesn't throw a secondary error that
hides the real failure.

---

## Layer 3 — End-to-End Tests

E2E tests validate **complete business journeys** from start to finish. No mocks, no shortcuts.

The critical question for E2E tests is: *what does a user actually do?*

Not "does POST /products return 201" — that's a component test.
The E2E question is: *"Can a product manager create a product, update its price,
confirm it appears in the catalog, deactivate it, and verify it disappears from
active listings?"*

```gherkin
Scenario: Product Manager creates, updates, searches, deactivates, and verifies a product

  # Create
  Given request newProduct
  When  method POST
  Then  status 201
  * def createdProductId = response.id

  # Update price
  Given url productsUrl + '/' + createdProductId
  And   request { price: 109.99 }
  When  method PATCH
  Then  status 200

  # Deactivate
  Given url productsUrl + '/' + createdProductId
  And   request { active: false }
  When  method PATCH
  Then  status 200

  # Verify excluded from active listings
  Given url productsUrl
  And   param active = true
  When  method GET
  Then  status 200
  * def activeIds = $response.content[*].id
  * assert activeIds.indexOf(createdProductId) < 0
```

**E2E tests run sequentially** (`parallel(1)`). Journey integrity requires ordered steps.

**E2E tests run nightly** or manually before a release. They are expensive.
Using them as a fast feedback loop is a mistake many teams make and regret.

---

## The Project Structure That Makes This Work

```
src/test/
├── java/
│   ├── mock/
│   │   └── MockServerManager.java      ← Lifecycle: start/stop mock server
│   ├── performance/
│   │   └── ProductCatalogSimulation.java ← Gatling simulation
│   └── runner/
│       ├── ComponentTestRunner.java     ← parallel(4), extends MockServerManager
│       ├── IntegrationTestRunner.java  ← parallel(2)
│       └── E2ETestRunner.java          ← parallel(1)
└── karate/
    ├── karate-config.js                ← Single config: local | dev | test
    ├── common/
    │   ├── auth.feature                ← Mock vs real OAuth2 dispatcher
    │   ├── headers.feature             ← Centralized header injection
    │   ├── assertions.feature          ← Reusable schema matchers
    │   └── cleanup.feature             ← 204/404-tolerant teardown
    ├── mock/
    │   └── product-mock-server.feature ← In-process service simulation
    ├── schemas/
    │   └── product-schema.json         ← JSON Schema for contract validation
    ├── component/, integration/, e2e/, security/, performance/
    └── data/                           ← JSON payloads, no inline hard-coding
```

**The `common/` layer is the most important part of this structure.**

Everything reusable lives there: authentication, headers, assertions, cleanup.
Any feature file can call `read('classpath:common/headers.feature')` and get
properly configured, authenticated headers in one line. When auth changes,
I update one file and every scenario picks it up automatically.

---

## The Configuration That Ties It Together

`karate-config.js` is the single source of truth for all environment-specific
values. No URL, credential, or timeout appears anywhere else.

```javascript
// karate-config.js (simplified)
function fn() {
  var env = karate.env || 'local';

  var config = { env: env, useMocks: false };

  if (env === 'local') {
    config.baseUrl  = 'http://localhost:8080';
    config.useMocks = true;
  } else if (env === 'dev') {
    config.baseUrl      = 'https://api-dev.products.internal';
    config.clientSecret = karate.env('DEV_CLIENT_SECRET');
  }

  // Mock server override: if MockServerManager is running,
  // redirect all traffic to the in-process server
  var mockPort = karate.properties['mock.server.port'];
  if (mockPort) {
    config.baseUrl  = 'http://localhost:' + mockPort;
    config.useMocks = true;
  }

  return config;
}
```

The mock server port override is the key mechanism: `ComponentTestRunner` starts
the mock server, publishes the port to system properties, and `karate-config.js`
picks it up. Component tests never reach a real service, even if the developer
has one running locally.

---

## Bonus: Gatling Performance Tests Using the Same Scenarios

One of Karate's underused features is the Gatling bridge. You can run Karate
scenarios as Gatling simulations — same DSL, same feature files, no duplication.

```scala
// ProductCatalogSimulation.scala
val listProducts = scenario("List Products")
  .exec(karateFeature("classpath:performance/product-perf.feature@read-list"))

setUp(
  listProducts.inject(
    rampUsers(50).during(30.seconds),
    constantUsersPerSec(10).during(2.minutes)
  )
).assertions(
  global.responseTime.percentile(99).lt(2000),
  global.successfulRequests.percent.gt(99)
)
```

Three load profiles available: `smoke` (1 user), `load` (50 concurrent), `stress` (ramp to 200).

```bash
mvn gatling:test -Pperformance -Dkarate.env=dev -Dgatling.profile=load
```

---

## The CI Pipeline

Three pipeline stages, three triggers:

```yaml
# GitHub Actions
component-tests:
  # Runs on every push and every PR
  run: mvn test -Pcomponent -Dkarate.env=local

integration-tests:
  needs: component-tests
  # Runs on merge to main/develop only
  if: github.ref == 'refs/heads/main'
  run: mvn test -Pintegration -Dkarate.env=dev

e2e-tests:
  needs: integration-tests
  # Runs nightly or on manual dispatch
  if: github.event_name == 'schedule'
  run: mvn test -Pe2e -Dkarate.env=test
```

Each stage saves test reports as CI artifacts — HTML reports for humans,
JUnit XML for pipeline dashboards.

---

## What This Strategy Solves in Practice

**Fast feedback loops.** Developers get component test results in 30 seconds,
not 20 minutes. They run them locally before committing because it's worth it.

**Noise reduction.** When the dev environment is down, integration tests fail.
Component tests still pass. Developers know: *"the service I built is correct,
the environment has a problem."*

**Maintainability.** New scenarios reuse `common/`. New environments add one block
to `karate-config.js`. New engineers understand the structure without a walkthrough.

**Production readiness.** Security tests, contract validation, performance baselines,
safe cleanup — these are not afterthoughts. They're part of the architecture.

---

## Key Takeaways

1. **Separate your test layers.** Component, integration, and E2E answer different questions at different costs. Don't run them the same way.

2. **Mock at the right level.** In-process mocking (Karate mock server) gives you full isolation without managing external mock infrastructure.

3. **Centralize everything reusable.** Auth, headers, assertions, cleanup — one place, called everywhere. The `common/` layer is non-negotiable.

4. **Externalize all configuration.** `karate-config.js` is the contract between your tests and your environments. No URLs, no credentials, no timeouts in feature files.

5. **Design for parallel safety.** Unique test data names are not optional. Cleanup that tolerates 404 is not optional. If you skip these, parallel test execution will eventually humiliate you.

6. **Reuse, don't replicate.** Gatling runs your Karate scenarios. Your performance test suite is 10 lines of Scala, not a second test codebase.

---

*The complete project is available at:*
*👉 github.com/YOUR_USERNAME/qa-automation-karate-microservice*

*Clone it, run the component tests locally (`mvn test -Pcomponent -Dkarate.env=local`),
and adapt it to your own microservice. All design decisions are documented in the code.*

---

*Mouna Mazhoudi is a Senior QA Automation Engineer and Test Lead based in Paris.
She specializes in API testing, microservice architectures, BDD automation, and CI/CD pipelines.*
*Connect on LinkedIn: linkedin.com/in/mouna-mazhoudi-a01851b9*
