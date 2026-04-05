# =============================================================================
# integration/product/product-crud.feature
#
# Test scope: INTEGRATION (real endpoints, no mocks)
# Purpose:    Validate the complete CRUD lifecycle against a running service
#
# Key differences vs component tests:
#   - Real authentication (OAuth2 token from real IdP)
#   - No stubs: database, messaging, downstream services are real
#   - State is created and cleaned up within the scenario
#   - Focus on component interaction, not business logic edge cases
#
# Design decisions:
#   - Each test scenario manages its own data lifecycle (create → test → delete)
#   - Tests are order-independent and can run in any sequence
#   - Created resources are cleaned up via @AfterScenario equivalent (cleanup step)
# =============================================================================

Feature: [INTEGRATION] Product CRUD Lifecycle

  Background:
    * call read('classpath:common/headers.feature')
    * url productsUrl
    * def payload = read('classpath:data/product-valid.json')

    # Track created IDs for cleanup
    * def createdIds = []


  # ── Create ───────────────────────────────────────────────────────────────────

  Scenario: [INT] Create product — real service responds with 201 and valid body

    Given request payload
    When  method POST
    Then  status 201

    * def product = response
    * call read('classpath:common/assertions.feature@assertProductShape')

    * match response.name     == payload.name
    * match response.price    == payload.price
    * match response.id       == '#uuid'

    # Validate Location header points to the created resource
    * def location = responseHeaders['Location'][0]
    * match location contains response.id

    # Cleanup
    * def createdId = response.id
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204


  # ── Read ─────────────────────────────────────────────────────────────────────

  Scenario: [INT] Retrieve product after creation — data persisted correctly

    # Create
    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201
    * def createdId = response.id

    # Retrieve and validate persistence
    Given url productsUrl + '/' + createdId
    When  method GET
    Then  status 200

    * match response.id       == createdId
    * match response.name     == payload.name
    * match response.price    == payload.price
    * match response.category == payload.category
    * match response.active   == true

    # Cleanup
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204


  Scenario: [INT] Retrieve product list — created product appears in results

    # Create
    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201
    * def createdId = response.id

    # Search by name — should appear in list
    Given url productsUrl
    And   param search = payload.name
    When  method GET
    Then  status 200

    * def ids = $response.content[*].id
    * assert ids.indexOf(createdId) >= 0

    # Cleanup
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204


  # ── Update ───────────────────────────────────────────────────────────────────

  Scenario: [INT] Full update persists all new values correctly

    # Create
    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201
    * def createdId   = response.id
    * def createdAt   = response.createdAt

    * def updatedPayload = read('classpath:data/product-updated.json')

    # Full update
    Given url productsUrl + '/' + createdId
    And   request updatedPayload
    When  method PUT
    Then  status 200

    * match response.id        == createdId
    * match response.name      == updatedPayload.name
    * match response.price     == updatedPayload.price
    * match response.createdAt == createdAt

    # Verify persistence via GET
    Given url productsUrl + '/' + createdId
    When  method GET
    Then  status 200
    * match response.name  == updatedPayload.name
    * match response.price == updatedPayload.price

    # Cleanup
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204


  Scenario: [INT] Partial update (PATCH) only modifies targeted fields

    # Create
    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201
    * def createdId       = response.id
    * def originalName    = response.name
    * def originalCategory = response.category

    # Patch price only
    Given url productsUrl + '/' + createdId
    And   request { price: 199.99 }
    When  method PATCH
    Then  status 200

    * match response.price    == 199.99
    * match response.name     == originalName
    * match response.category == originalCategory

    # Cleanup
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204


  # ── Delete ───────────────────────────────────────────────────────────────────

  Scenario: [INT] Deleted product is no longer accessible

    # Create
    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201
    * def createdId = response.id

    # Delete
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204

    # Verify it's gone
    Given url productsUrl + '/' + createdId
    When  method GET
    Then  status 404


  # ── Cross-cutting: Response time SLA ─────────────────────────────────────────

  Scenario: [INT] API responds within acceptable SLA under normal load

    Given request payload
    When  method POST
    Then  status 201
    * def createdId = response.id

    # Assert response time is within 2 seconds
    * assert responseTime < 2000

    Given url productsUrl + '/' + createdId
    When  method GET
    Then  status 200
    * assert responseTime < 1000

    # Cleanup
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204
