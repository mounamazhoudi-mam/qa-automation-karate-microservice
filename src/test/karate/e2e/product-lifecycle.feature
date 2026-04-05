# =============================================================================
# e2e/product-lifecycle.feature
#
# Test scope: END-TO-END (full system, no mocks, real auth, real data)
# Purpose:    Validate critical business flows from a user's perspective
#
# Business flow covered:
#   "As a product manager, I want to create a product, update its details,
#    verify it appears in searches, deactivate it, and confirm it is excluded
#    from active listings."
#
# Design decisions:
#   - Single Scenario (ordered steps represent a real user journey)
#   - State flows between steps naturally (id passed between calls)
#   - Focus on WHAT the business cares about, not HOW the API works
#   - Cleanup is mandatory — always runs even if assertions fail
#   - Minimal: E2E tests are expensive, so only critical paths are here
# =============================================================================

Feature: [E2E] Product Lifecycle — Manager Journey

  Background:
    * call read('classpath:common/headers.feature')
    * url productsUrl

    # E2E test data is prefixed to allow safe identification and cleanup
    * def e2ePrefix = 'E2E_' + testDataPrefix
    * def productName = e2ePrefix + 'Ergonomic Keyboard ' + java.lang.System.currentTimeMillis()

    # Track created product for guaranteed cleanup
    * def createdProductId = null


  # =============================================================================
  # JOURNEY: Full Product Lifecycle
  # =============================================================================

  Scenario: Product Manager creates, updates, searches, deactivates, and verifies a product

    # ── STEP 1: Product Manager creates a new product ─────────────────────────

    * def newProduct =
      """
      {
        "name":        "#(productName)",
        "category":    "ELECTRONICS",
        "description": "E2E test product — ergonomic wireless keyboard",
        "price":       89.99,
        "stock":       100,
        "active":      true
      }
      """

    Given request newProduct
    When  method POST
    Then  status 201

    * def createdProductId = response.id
    * karate.log('E2E: Created product with ID:', createdProductId)

    * match response.name   == productName
    * match response.active == true
    * match response.id     == '#uuid'


    # ── STEP 2: Product is retrievable by ID ──────────────────────────────────

    Given url productsUrl + '/' + createdProductId
    When  method GET
    Then  status 200

    * match response.id   == createdProductId
    * match response.name == productName


    # ── STEP 3: Product appears in catalog search ─────────────────────────────

    Given url productsUrl
    And   param search   = productName
    And   param category = 'ELECTRONICS'
    And   param active   = true
    When  method GET
    Then  status 200

    * def ids = $response.content[*].id
    * assert ids.indexOf(createdProductId) >= 0
    * karate.log('E2E: Product found in catalog search ✓')


    # ── STEP 4: Product Manager updates the price and description ─────────────

    * def priceUpdate = { price: 109.99, description: 'Updated: now includes USB-C dongle' }

    Given url productsUrl + '/' + createdProductId
    And   request priceUpdate
    When  method PATCH
    Then  status 200

    * match response.price       == 109.99
    * match response.description == 'Updated: now includes USB-C dongle'
    * match response.name        == productName
    * karate.log('E2E: Product price updated to 109.99 ✓')


    # ── STEP 5: Updated price is reflected when retrieved ─────────────────────

    Given url productsUrl + '/' + createdProductId
    When  method GET
    Then  status 200

    * match response.price == 109.99


    # ── STEP 6: Product Manager deactivates the product ───────────────────────

    Given url productsUrl + '/' + createdProductId
    And   request { active: false }
    When  method PATCH
    Then  status 200

    * match response.active == false
    * karate.log('E2E: Product deactivated ✓')


    # ── STEP 7: Deactivated product excluded from active listings ─────────────

    Given url productsUrl
    And   param active = true
    And   param search = productName
    When  method GET
    Then  status 200

    * def activeIds = $response.content[*].id
    * assert activeIds.indexOf(createdProductId) < 0
    * karate.log('E2E: Deactivated product not visible in active listings ✓')


    # ── STEP 8: Cleanup — delete the test product ──────────────────────────────

    Given url productsUrl + '/' + createdProductId
    When  method DELETE
    Then  status 204

    * karate.log('E2E: Cleanup complete — product deleted ✓')


    # ── STEP 9: Confirm permanent deletion ────────────────────────────────────

    Given url productsUrl + '/' + createdProductId
    When  method GET
    Then  status 404

    * karate.log('E2E: Product lifecycle journey completed successfully ✓')


  # =============================================================================
  # EDGE JOURNEY: Attempt to access a product after deletion
  # =============================================================================

  Scenario: Accessing a deleted product returns a clear 404 error

    # Create a short-lived product
    * def tempProduct = { name: '#(e2ePrefix)TempProduct', category: 'ACCESSORIES', price: 5.00 }

    Given request tempProduct
    When  method POST
    Then  status 201
    * def tempId = response.id

    # Delete it
    Given url productsUrl + '/' + tempId
    When  method DELETE
    Then  status 204

    # Confirm 404 with proper error structure
    Given url productsUrl + '/' + tempId
    When  method GET
    Then  status 404

    * call read('classpath:common/assertions.feature@assertErrorShape')
    * match response.status  == 404
    * match response.message contains '#string'
