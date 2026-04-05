# qa-automation-karate-microservice

> **A production-grade QA automation framework for REST microservice testing.**
> Built with Karate DSL, Java 17, Maven, and GitLab CI.

---

## What This Project Demonstrates

This is not a tutorial project. It is the kind of framework a senior QA automation
engineer builds when joining a product team: structured, opinionated, maintainable,
and designed to evolve with the product.

If you are a recruiter or technical evaluator, here is what you will find:

| Skill | Where to look |
|---|---|
| Three-layer test strategy (component / integration / E2E) | `component/`, `integration/`, `e2e/` |
| Environment-aware configuration, no hard-coded values | `karate-config.js` |
| Reusable authentication, headers, assertions | `common/` |
| JSON Schema / API contract validation | `schemas/product-schema.json` |
| Security testing (auth matrix across all endpoints) | `security/auth-matrix.feature` |
| Safe test data lifecycle management | `common/cleanup.feature` |
| Parallel execution with race condition awareness | `*TestRunner.java` |
| CI/CD pipeline with environment-gated stages | `.gitlab-ci.yml` |
| BDD scenarios readable by non-technical stakeholders | Every `.feature` file |

---

## The API Under Test

The framework tests a **Product Catalog Microservice** — a realistic payment-adjacent
REST service with standard CRUD operations and OAuth2 authentication.

| Method | Endpoint | Description |
|---|---|---|
| `POST` | `/api/v1/products` | Create a new product |
| `GET` | `/api/v1/products` | List products (paginated, filterable) |
| `GET` | `/api/v1/products/{id}` | Retrieve by ID |
| `PUT` | `/api/v1/products/{id}` | Full replacement update |
| `PATCH` | `/api/v1/products/{id}` | Partial update |
| `DELETE` | `/api/v1/products/{id}` | Delete (with idempotency verification) |

---

## Test Strategy

### Why three layers?

Each layer answers a different question at a different cost.

```
        /\
       /E2E\         <- Did the business flow work end-to-end?
      /------\          Slow. Run nightly. Manual on release.
     /  Integ \      <- Did the real service persist and respond correctly?
    /----------\        Medium. Run post-deploy to dev.
   / Component  \    <- Does the contract and business logic hold?
  /--------------\      Fast. Run on every commit and every PR.
```

Running all three at once defeats the purpose.
Each layer is triggered at a different pipeline stage.

---

### Layer 1 — Component Tests

**What:** API contract and business logic in isolation.
**Mocks:** Authentication mocked. No database, no downstream services.
**Speed:** Full suite under 30 seconds.
**Trigger:** Every commit, every pull request.

Scenarios per endpoint: happy path, validation errors, auth rejection, business rule enforcement.

---

### Layer 2 — Integration Tests

**What:** Real service, real database, real authentication.
**Mocks:** None.
**Speed:** 1-3 minutes.
**Trigger:** Post-deploy to dev environment.

Each scenario manages its own data lifecycle: create, assert, delete.
Tests are order-independent and parallel-safe.

---

### Layer 3 — End-to-End Tests

**What:** A complete business journey from a product manager's perspective.
**Mocks:** None.
**Speed:** 5-10 minutes.
**Trigger:** Nightly schedule or manual pre-release gate.

Journey: Create > Retrieve > Search > Update price > Verify persistence > Deactivate > Confirm exclusion from active listings > Delete > Confirm 404.

---

## Project Structure

```
qa-automation-karate-microservice/
|
+-- .gitlab-ci.yml                         # 3-stage CI pipeline
+-- pom.xml                                # Maven build + 3 execution profiles
|
+-- src/test/
    +-- java/runner/
    |   +-- ComponentTestRunner.java        # parallel(4)
    |   +-- IntegrationTestRunner.java      # parallel(2)
    |   +-- E2ETestRunner.java              # parallel(1) - journey integrity
    |
    +-- karate/
        +-- karate-config.js               # Env config: local | dev | test
        +-- schemas/
        |   +-- product-schema.json        # JSON Schema contract validation
        +-- common/
        |   +-- auth.feature               # Mock vs real OAuth2 dispatcher
        |   +-- auth-real.feature          # Real client_credentials flow
        |   +-- headers.feature            # Centralized header injection
        |   +-- assertions.feature         # Reusable schema matchers
        |   +-- cleanup.feature            # Safe test data teardown
        +-- data/
        |   +-- product-valid.json
        |   +-- product-updated.json
        +-- component/product/
        |   +-- create-product.feature     # 8 scenarios
        |   +-- read-product.feature       # 7 scenarios
        |   +-- update-product.feature     # 8 scenarios
        |   +-- delete-product.feature     # 6 scenarios
        +-- integration/product/
        |   +-- product-crud.feature       # 7 real-service scenarios
        +-- security/
        |   +-- auth-matrix.feature        # Token matrix x all endpoints
        +-- e2e/
            +-- product-lifecycle.feature  # 2 full business journeys
```

---

## How to Run

### Prerequisites
- Java 17+
- Maven 3.8+

### Component tests (no environment needed)
```bash
mvn test -Pcomponent -Dkarate.env=local
```

### Integration tests
```bash
mvn test -Pintegration -Dkarate.env=dev \
  -DDEV_CLIENT_ID=... \
  -DDEV_CLIENT_SECRET=...
```

### E2E tests
```bash
mvn test -Pe2e -Dkarate.env=test \
  -DTEST_CLIENT_ID=... \
  -DTEST_CLIENT_SECRET=...
```

### Reports
```
target/karate-reports/karate-summary.html   <- human-readable
target/karate-reports/*.json                <- CI artifact ingestion
```

---

## Key Engineering Decisions

**No credentials in the codebase.**
All secrets are resolved at runtime from environment variables or CI secret stores.
Committing a credential to this repository is structurally impossible.

**Mock-first for component tests.**
Component tests use a mock bearer token and run on any machine with no network access.
Fast, deterministic, zero external dependencies.

**Parallel-safe test data.**
All integration/E2E test data is name-stamped with `uniqueSuffix()` (timestamp + random suffix).
Two parallel runs never produce colliding data, even when the API enforces name uniqueness.

**Cleanup tolerates failure.**
`cleanup.feature` accepts both 204 (deleted) and 404 (already gone).
A mid-scenario test failure does not produce a secondary cleanup error that hides the real one.

**Retry only on real environments.**
Retry logic (3 attempts, 2s interval) applies only when `useMocks = false`.
Retrying a deterministic mock failure is meaningless and masks real bugs.

---

## CI/CD Pipeline

```
Every commit / PR         ->  component tests  (local,   ~30s)
Merge to main / develop   ->  integration tests (dev,    ~2min)
Manual / nightly schedule ->  E2E tests         (staging, ~8min)
```

All stages save test reports as CI artifacts on failure and success.

---

## About the Author

**Mouna Mazhoudi** — Senior QA Automation Engineer / Test Lead
Paris, France | mouna.mazhoudi@gmail.com
https://www.linkedin.com/in/mouna-mazhoudi-a01851b9/

10 years of QA automation experience across fintech, insurance, real estate,
and e-commerce. Currently Test Lead at Ingenico, responsible for QA strategy,
automation frameworks, and CI/CD pipelines across multiple payment microservices.
