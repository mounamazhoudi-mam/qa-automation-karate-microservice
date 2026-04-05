# Senior QA Review — qa-automation-karate-microservice

## Overall Assessment

The project is structurally sound and demonstrates a clear understanding of
the testing pyramid, environment separation, and reusable design patterns.
A junior or mid-level engineer would not produce this architecture. However,
a production team would raise the following issues before merging to main.

---

## CRITICAL — Must Fix

### 1. No contract validation (API schema drift risk)
The project validates response shape via custom `assertions.feature` matchers,
but there is no JSON Schema or OpenAPI contract validation.
If the service changes a field type silently, tests may still pass.

**Fix:** Add schema validation using Karate's built-in JSON Schema support
or validate against the OpenAPI spec directly.

```gherkin
# In assertions.feature — add schema file validation
* def schema = read('classpath:schemas/product-schema.json')
* match response == schema
```

Add `src/test/karate/schemas/product-schema.json`:
```json
{
  "id":        "#uuid",
  "name":      "#string",
  "price":     "#number",
  "category":  "#string",
  "active":    "#boolean",
  "createdAt": "#string",
  "updatedAt": "#string"
}
```

---

### 2. No test data isolation strategy documented
Integration and E2E tests create real data. If a test fails mid-scenario,
the cleanup step is never reached → data leaks into the environment.

**Fix:** Add a `@AfterAll` cleanup hook using Karate's `karate.callSingle()`
and maintain a cleanup registry.

```javascript
// In karate-config.js — register cleanup function
config.cleanup = function(ids) {
  ids.forEach(function(id) {
    karate.call('classpath:common/cleanup.feature', { productId: id });
  });
};
```

Add `common/cleanup.feature`:
```gherkin
@ignore
Feature: Test data cleanup

  Scenario: Delete product by ID
    * call read('classpath:common/headers.feature')
    Given url productsUrl + '/' + productId
    When  method DELETE
    # Accept both 204 (deleted) and 404 (already gone) — both are clean states
    * match [204, 404] contains responseStatus
```

---

### 3. No negative contract test for unexpected fields
The current assertions validate that required fields are present,
but do not reject responses that contain unexpected fields.
A breaking API change that adds a mandatory field won't be detected
until a downstream consumer fails.

**Fix:** Use `#object` strict matching where field set must be exact:
```gherkin
* match response ==
  """
  {
    "id":        "#uuid",
    "name":      "#string",
    "category":  "#string",
    "price":     "#number",
    "stock":     "#number",
    "active":    "#boolean",
    "createdAt": "#string",
    "updatedAt": "#string",
    "tags":      "##array"
  }
  """
```
The `##` prefix marks optional fields. All others are exact.

---

## HIGH — Should Fix

### 4. No retry mechanism for flaky network calls (integration/E2E)
Integration and E2E tests hit real services. Transient network failures
will cause false negatives in CI without retry logic.

**Fix:** Add retry configuration in `karate-config.js`:
```javascript
// Retry up to 3 times with 2s delay for integration/e2e
if (!config.useMocks) {
  karate.configure('retry', { count: 3, interval: 2000 });
}
```

Use in feature files for calls that may be eventually consistent:
```gherkin
Given url productsUrl + '/' + createdId
And   retry until response.active == false
When  method GET
Then  status 200
```

---

### 5. Parallel execution in integration tests risks race conditions
`IntegrationTestRunner` uses `parallel(2)`. If two scenarios create products
with the same name and the API enforces uniqueness, tests will fail
non-deterministically.

**Fix:** All test data must include a unique timestamp or UUID suffix.
```javascript
// In karate-config.js
config.uniqueSuffix = function() {
  return '_' + java.lang.System.currentTimeMillis();
};
```

```gherkin
* def productName = 'Test Product' + uniqueSuffix()
```

---

### 6. No assertion on response headers beyond Location
The project checks the `Location` header on create, but ignores:
- `Content-Type: application/json` (contract)
- `Cache-Control` (caching behavior)
- `X-Request-Id` or correlation ID echo-back (observability)

**Fix:** Add header assertions to the integration suite:
```gherkin
* match responseHeaders['Content-Type'][0] contains 'application/json'
* match responseHeaders['X-Correlation-Id'] == '#present'
```

---

### 7. No boundary/limit testing on numeric fields
`price`, `stock`, and pagination `size` are numeric inputs.
No scenarios test maximum values, decimal precision, or integer overflow.

**Fix:** Add data-driven boundary scenarios using Karate Examples:
```gherkin
Scenario Outline: Price boundary validation
  * def payload = { name: 'BoundaryTest', category: 'ELECTRONICS', price: <price> }
  Given request payload
  When  method POST
  Then  status <expectedStatus>

  Examples:
    | price          | expectedStatus |
    | 0.01           | 201            |
    | 99999.99       | 201            |
    | 0              | 400            |
    | -0.01          | 400            |
    | 100000.00      | 400            |
    | 1.999          | 400            |
```

---

## MEDIUM — Nice to Have

### 8. No performance baseline in the component layer
Response time assertions only exist in the integration suite.
The component suite should assert that mock-backed responses return
under a baseline threshold (e.g., 500ms) to detect framework overhead.

---

### 9. No tagging strategy for selective test execution
Karate supports `@tags` for selective execution, but the project doesn't
use them within feature files. A team running only smoke tests before
a hotfix deploy has no way to run a targeted subset.

**Fix:** Add tags to scenarios:
```gherkin
@smoke @create
Scenario: Successfully create a product with valid payload
```
Then run: `mvn test -Pcomponent -Dkarate.options="--tags @smoke"`

---

### 10. No dedicated security test layer
Authentication and authorization checks are distributed across CRUD feature
files. Security scenarios should be consolidated and extended into a
dedicated `security/` layer with systematic role-based testing.

**Fix:** Add `src/test/karate/security/auth-matrix.feature` that tests every
endpoint against: no token / expired token / wrong scope / correct token.

---

### 11. README uses `<n>` tag in pom.xml (XML typo)
The `pom.xml` uses `<n>` instead of `<name>`. Maven will still build
but the project name won't be recognized correctly by some tooling.

**Fix:**
```xml
<name>qa-automation-karate-microservice</name>
```

---

## Summary Scorecard

| Category                    | Current | Target |
|-----------------------------|---------|--------|
| Project structure           | ✅ 9/10 | 10/10  |
| Reusability                 | ✅ 8/10 | 10/10  |
| Contract validation         | ⚠️ 5/10 | 9/10   |
| Test data management        | ⚠️ 6/10 | 9/10   |
| Error scenario coverage     | ✅ 7/10 | 9/10   |
| Security coverage           | ⚠️ 6/10 | 9/10   |
| CI/CD readiness             | ✅ 8/10 | 10/10  |
| Observability / reporting   | ⚠️ 6/10 | 9/10   |
| Documentation               | ✅ 9/10 | 10/10  |

**Overall: 7.1/10 → Target: 9.4/10 with the above fixes applied.**
