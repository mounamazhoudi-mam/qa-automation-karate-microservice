# =============================================================================
# component/product/create-product.feature
#
# Test scope: COMPONENT (isolated, mocked dependencies)
# Purpose:    Validate POST /api/v1/products business logic and contract
#
# What is mocked:
#   - Authentication (mock token, no real IdP call)
#   - No downstream service dependencies
#
# Design decisions:
#   - Schema-level assertions via shared assertions.feature
#   - Business rules explicitly validated (required fields, price > 0)
#   - Error scenarios included at this layer (cheap to run, no real infra)
# =============================================================================

Feature: [COMPONENT] Create Product

  Background:
    * call read('classpath:common/headers.feature')
    * url productsUrl
    * def validProduct = read('classpath:data/product-valid.json')


  # ── Happy Path ──────────────────────────────────────────────────────────────

  Scenario: Successfully create a product with valid payload

    Given request validProduct
    When  method POST
    Then  status 201

    # Validate response structure
    * def product = response
    * call read('classpath:common/assertions.feature@assertProductShape')

    # Validate business rules: response reflects the input
    * match response.name     == validProduct.name
    * match response.category == validProduct.category
    * match response.price    == validProduct.price
    * match response.stock    == validProduct.stock
    * match response.active   == true

    # Validate server-generated fields exist
    * match response.id        == '#uuid'
    * match response.createdAt == '#present'
    * match response.updatedAt == '#present'

    # Validate Location header is returned
    * match responseHeaders['Location'][0] contains '/api/v1/products/'


  Scenario: Create product with minimum required fields only

    Given request { name: 'Minimal Product', category: 'ACCESSORIES', price: 1.00 }
    When  method POST
    Then  status 201

    * match response.name   == 'Minimal Product'
    * match response.stock  == '#number'
    * match response.active == '#boolean'


  # ── Validation / Error Scenarios ────────────────────────────────────────────

  Scenario: Reject creation when name is missing

    * def payload = { category: 'ELECTRONICS', price: 50.00 }

    Given request payload
    When  method POST
    Then  status 400

    * def response = response
    * call read('classpath:common/assertions.feature@assertErrorShape')
    * match response.message contains 'name'


  Scenario: Reject creation when price is zero

    * def payload = karate.merge(validProduct, { price: 0 })

    Given request payload
    When  method POST
    Then  status 400

    * match response.message contains 'price'


  Scenario: Reject creation when price is negative

    * def payload = karate.merge(validProduct, { price: -10.00 })

    Given request payload
    When  method POST
    Then  status 400

    * match response.message contains 'price'


  Scenario: Reject creation with an unsupported category value

    * def payload = karate.merge(validProduct, { category: 'UNKNOWN_CATEGORY' })

    Given request payload
    When  method POST
    Then  status 400

    * match response.message contains 'category'


  Scenario: Reject creation when request body is empty

    Given request {}
    When  method POST
    Then  status 400


  # ── Security ────────────────────────────────────────────────────────────────

  Scenario: Reject unauthenticated request

    * configure headers = { 'Content-Type': 'application/json' }

    Given request validProduct
    When  method POST
    Then  status 401

    * match response.error == '#string'


  Scenario: Reject request with invalid token

    * configure headers = { 'Content-Type': 'application/json', 'Authorization': 'Bearer invalid-token-xyz' }

    Given request validProduct
    When  method POST
    Then  status 401
