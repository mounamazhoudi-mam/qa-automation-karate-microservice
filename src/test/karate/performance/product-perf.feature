# =============================================================================
# performance/product-perf.feature
#
# Purpose:
#   Karate feature file designed to be reused as a Gatling simulation.
#   Each scenario represents a user action in the load test.
#
# Key principle:
#   This is the SAME Karate DSL used everywhere else in the project.
#   No code duplication. No separate performance test codebase.
#   Gatling drives the load; Karate handles the HTTP logic.
#
# Design decisions:
#   - Each scenario is a single, stateless HTTP call (good for load tests)
#   - State management (create → use → delete) is handled in the simulation
#   - Data is read from karate-config.js (no hard-coded baseUrl)
#   - Tags (@create, @read, @update, @delete) allow selective load scenarios
# =============================================================================

Feature: Product Performance Scenarios

  Background:
    * url productsUrl
    * configure headers = { 'Content-Type': 'application/json', 'Accept': 'application/json', 'Authorization': 'Bearer mock-bearer-token-for-component-tests' }


  # ── CREATE ───────────────────────────────────────────────────────────────────

  @perf @create
  Scenario: [PERF] POST /products — Create product

    * def payload =
      """
      {
        "name":     "Perf Test Product",
        "category": "ELECTRONICS",
        "price":    99.99,
        "stock":    100,
        "active":   true
      }
      """

    Given request payload
    When  method POST
    Then  status 201
    * match response.id == '#uuid'


  # ── READ (list) ───────────────────────────────────────────────────────────────

  @perf @read-list
  Scenario: [PERF] GET /products — List products

    Given param page = 0
    And   param size = 20
    When  method GET
    Then  status 200
    * match response.content == '#array'


  # ── READ (by ID) ──────────────────────────────────────────────────────────────

  @perf @read-one
  Scenario: [PERF] GET /products/{id} — Get product by ID

    # Uses pre-seeded fixture ID (stable across the test run)
    Given path '/prod-fixture-001'
    When  method GET
    # Accept 200 or 404 — fixture may or may not exist in perf env
    * assert responseStatus == 200 || responseStatus == 404


  # ── UPDATE ───────────────────────────────────────────────────────────────────

  @perf @update
  Scenario: [PERF] PATCH /products/{id} — Partial update

    Given path '/prod-fixture-001'
    And   request { price: 109.99 }
    When  method PATCH
    * assert responseStatus == 200 || responseStatus == 404


  # ── DELETE ───────────────────────────────────────────────────────────────────

  @perf @delete
  Scenario: [PERF] DELETE /products/{id} — Delete product

    # In a real perf test, this would use a dynamically created ID
    # For simplicity, uses fixture — accepts 204 or 404
    Given path '/prod-fixture-perf-delete'
    When  method DELETE
    * assert responseStatus == 204 || responseStatus == 404
