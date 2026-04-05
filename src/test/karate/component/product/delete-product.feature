# =============================================================================
# component/product/delete-product.feature
#
# Test scope: COMPONENT (isolated, mocked dependencies)
# Purpose:    Validate DELETE /api/v1/products/{id}
#
# Scenarios covered:
#   - Successful deletion returns 204 with empty body
#   - Idempotency: deleting the same resource twice returns 404
#   - Deletion of non-existent resource returns 404
#   - Unauthorized deletion is rejected
# =============================================================================

Feature: [COMPONENT] Delete Product

  Background:
    * call read('classpath:common/headers.feature')
    * url productsUrl


  # ── Happy Path ───────────────────────────────────────────────────────────────

  Scenario: Successfully delete an existing product

    # First create a product to ensure it exists (isolated from fixture)
    * def payload = read('classpath:data/product-valid.json')

    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201

    * def createdId = response.id

    # Now delete it
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204

    # Response body must be empty
    * match response == ''


  # ── Idempotency ──────────────────────────────────────────────────────────────

  Scenario: Deleting the same product twice returns 404 on second attempt

    * def payload = read('classpath:data/product-valid.json')

    # Create
    Given url productsUrl
    And   request payload
    When  method POST
    Then  status 201
    * def createdId = response.id

    # First delete → 204
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 204

    # Second delete → 404 (resource is gone)
    Given url productsUrl + '/' + createdId
    When  method DELETE
    Then  status 404


  # ── Verify Resource No Longer Retrievable After Deletion ─────────────────────

  Scenario: GET returns 404 after product is deleted

    * def payload = read('classpath:data/product-valid.json')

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

    # Confirm gone
    Given url productsUrl + '/' + createdId
    When  method GET
    Then  status 404


  # ── Error Scenarios ──────────────────────────────────────────────────────────

  Scenario: Return 404 when deleting a non-existent product

    Given path '/product-id-that-does-not-exist'
    When  method DELETE
    Then  status 404

    * call read('classpath:common/assertions.feature@assertErrorShape')


  # ── Security ────────────────────────────────────────────────────────────────

  Scenario: Reject unauthenticated DELETE request

    * configure headers = { 'Accept': 'application/json' }

    Given path '/prod-fixture-001'
    When  method DELETE
    Then  status 401
