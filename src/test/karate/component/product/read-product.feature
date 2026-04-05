# =============================================================================
# component/product/read-product.feature
#
# Test scope: COMPONENT (isolated, mocked dependencies)
# Purpose:    Validate GET /api/v1/products and GET /api/v1/products/{id}
#
# Scenarios covered:
#   - Retrieve all products (paginated)
#   - Retrieve a single product by ID
#   - Filter products by category
#   - Handle non-existent resource (404)
#   - Handle malformed ID (400)
# =============================================================================

Feature: [COMPONENT] Read Product

  Background:
    * call read('classpath:common/headers.feature')
    * url productsUrl

    # Seed a known product ID for read scenarios
    # In component tests, this is a mock-stable fixture ID
    * def knownProductId = 'prod-fixture-001'


  # ── Get All Products (Paginated) ─────────────────────────────────────────────

  Scenario: Retrieve all products with default pagination

    Given path '/'
    When  method GET
    Then  status 200

    * call read('classpath:common/assertions.feature@assertPaginationEnvelope')
    * match response.content[*] contains deep { id: '#string', name: '#string', price: '#number' }


  Scenario: Retrieve products with explicit pagination parameters

    Given path '/'
    And   param page = 0
    And   param size = 5
    When  method GET
    Then  status 200

    * match response.size            == 5
    * match response.content.length  <= 5


  Scenario: Filter products by category

    Given path '/'
    And   param category = 'ELECTRONICS'
    When  method GET
    Then  status 200

    * def categories = $response.content[*].category
    * match each categories == 'ELECTRONICS'


  Scenario: Filter products by active status

    Given path '/'
    And   param active = true
    When  method GET
    Then  status 200

    * def statuses = $response.content[*].active
    * match each statuses == true


  # ── Get Single Product ───────────────────────────────────────────────────────

  Scenario: Retrieve a single product by its ID

    Given path '/' + knownProductId
    When  method GET
    Then  status 200

    * def product = response
    * call read('classpath:common/assertions.feature@assertProductShape')
    * match response.id == knownProductId


  # ── Error Scenarios ──────────────────────────────────────────────────────────

  Scenario: Return 404 for a non-existent product ID

    Given path '/non-existent-product-id-00000'
    When  method GET
    Then  status 404

    * call read('classpath:common/assertions.feature@assertErrorShape')
    * match response.status == 404


  Scenario: Return 400 for a structurally invalid ID format

    Given path '/!!invalid--id!!'
    When  method GET
    Then  status 400


  # ── Security ────────────────────────────────────────────────────────────────

  Scenario: Reject unauthenticated GET request

    * configure headers = { 'Accept': 'application/json' }

    Given path '/' + knownProductId
    When  method GET
    Then  status 401
