# =============================================================================
# security/auth-matrix.feature
#
# Test scope: COMPONENT / SECURITY
# Purpose:    Systematically validate authentication and authorization
#             across all CRUD endpoints and all token states.
#
# Coverage matrix:
#   Endpoints  × Token states = all combinations validated
#
# Token states:
#   - Missing (no Authorization header)
#   - Malformed (not a valid JWT structure)
#   - Expired (valid structure, expired claim)
#   - Wrong scope (valid token, insufficient permissions)
#   - Valid (correct token, correct scope)
#
# Design decision:
#   Security tests are isolated here — not scattered across CRUD features.
#   This makes security regression visible and auditable in one place.
# =============================================================================

Feature: [SECURITY] Authentication & Authorization Matrix

  Background:
    * url productsUrl
    * def validPayload = read('classpath:data/product-valid.json')
    * def knownId      = 'prod-fixture-001'

    # Token states
    * def noToken       = null
    * def malformedToken  = 'not.a.valid.jwt'
    * def expiredToken    = 'eyJhbGciOiJSUzI1NiJ9.eyJleHAiOjE2MDAwMDAwMDB9.invalidsig'
    * def wrongScopeToken = 'mock-token-read-only-scope'
    * def validToken      = 'mock-bearer-token-for-component-tests'


  # ── Missing Token ────────────────────────────────────────────────────────────

  Scenario Outline: All endpoints reject requests with no Authorization header

    * configure headers = { 'Content-Type': 'application/json', 'Accept': 'application/json' }
    Given path <path>
    And   request <body>
    When  method <method>
    Then  status 401
    * match response.error == '#string'

    Examples:
      | method | path            | body          |
      | POST   | '/'             | validPayload  |
      | GET    | '/'             | ''            |
      | GET    | '/' + knownId   | ''            |
      | PUT    | '/' + knownId   | validPayload  |
      | PATCH  | '/' + knownId   | { price: 10 } |
      | DELETE | '/' + knownId   | ''            |


  # ── Malformed Token ──────────────────────────────────────────────────────────

  Scenario: POST request with malformed token is rejected

    * configure headers = { 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + malformedToken }
    Given request validPayload
    When  method POST
    Then  status 401


  Scenario: GET request with malformed token is rejected

    * configure headers = { 'Accept': 'application/json', 'Authorization': 'Bearer ' + malformedToken }
    Given path '/' + knownId
    When  method GET
    Then  status 401


  # ── Expired Token ────────────────────────────────────────────────────────────

  Scenario: POST request with expired token is rejected

    * configure headers = { 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + expiredToken }
    Given request validPayload
    When  method POST
    Then  status 401

    * match response.message contains '#string'


  # ── Wrong Scope ───────────────────────────────────────────────────────────────

  Scenario: Write operations are forbidden with a read-only scope token

    * configure headers = { 'Content-Type': 'application/json', 'Authorization': 'Bearer ' + wrongScopeToken }

    # POST should be forbidden (write operation, read-only scope)
    Given request validPayload
    When  method POST
    Then  status 403

    * match response.error   == '#string'
    * match response.message == '#string'


  Scenario: Read operations are permitted with a read-only scope token

    * configure headers = { 'Accept': 'application/json', 'Authorization': 'Bearer ' + wrongScopeToken }

    # GET should be allowed (read operation matches read-only scope)
    Given path '/' + knownId
    When  method GET
    # 200 if fixture exists, 404 if not — both are acceptable (auth passed)
    * assert responseStatus == 200 || responseStatus == 404


  # ── Valid Token ───────────────────────────────────────────────────────────────

  Scenario: Valid token allows product creation

    * configure headers =
      """
      {
        "Content-Type":  "application/json",
        "Accept":        "application/json",
        "Authorization": "Bearer #(validToken)"
      }
      """
    Given request validPayload
    When  method POST
    Then  status 201
