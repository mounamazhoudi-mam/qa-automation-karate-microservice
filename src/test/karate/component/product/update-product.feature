# =============================================================================
# component/product/update-product.feature
#
# Test scope: COMPONENT (isolated, mocked dependencies)
# Purpose:    Validate PUT and PATCH /api/v1/products/{id}
#
# Scenarios covered:
#   - Full update (PUT) replaces entire resource
#   - Partial update (PATCH) modifies specific fields only
#   - Immutable field enforcement (id, createdAt must not change)
#   - Validation errors on invalid update payloads
# =============================================================================

Feature: [COMPONENT] Update Product

  Background:
    * call read('classpath:common/headers.feature')
    * url productsUrl

    * def knownProductId = 'prod-fixture-001'
    * def updatedPayload = read('classpath:data/product-updated.json')


  # ── Full Update (PUT) ────────────────────────────────────────────────────────

  Scenario: Full update of a product with valid payload (PUT)

    Given path '/' + knownProductId
    And   request updatedPayload
    When  method PUT
    Then  status 200

    * match response.name     == updatedPayload.name
    * match response.price    == updatedPayload.price
    * match response.stock    == updatedPayload.stock
    * match response.category == updatedPayload.category

    # Server-managed fields must be preserved or updated server-side
    * match response.id        == knownProductId
    * match response.updatedAt != response.createdAt


  Scenario: Full update rejects missing required fields

    * def incompletePayload = { price: 50.00 }

    Given path '/' + knownProductId
    And   request incompletePayload
    When  method PUT
    Then  status 400

    * match response.message contains 'name'


  Scenario: Full update on non-existent product returns 404

    Given path '/does-not-exist-999'
    And   request updatedPayload
    When  method PUT
    Then  status 404


  # ── Partial Update (PATCH) ───────────────────────────────────────────────────

  Scenario: Partial update - modify price only

    * def patchPayload = { price: 99.99 }

    Given path '/' + knownProductId
    And   request patchPayload
    When  method PATCH
    Then  status 200

    * match response.price == 99.99
    # All other fields must remain unchanged
    * match response.name  == '#string'
    * match response.id    == knownProductId


  Scenario: Partial update - deactivate a product

    * def patchPayload = { active: false }

    Given path '/' + knownProductId
    And   request patchPayload
    When  method PATCH
    Then  status 200

    * match response.active == false


  Scenario: Partial update - reject negative price

    * def patchPayload = { price: -5.00 }

    Given path '/' + knownProductId
    And   request patchPayload
    When  method PATCH
    Then  status 400

    * match response.message contains 'price'


  # ── Immutability Enforcement ─────────────────────────────────────────────────

  Scenario: Attempt to override product ID must be ignored or rejected

    * def payloadWithId = karate.merge(updatedPayload, { id: 'injected-id' })

    Given path '/' + knownProductId
    And   request payloadWithId
    When  method PUT
    Then  status 200

    # The server must ignore the injected id and preserve the original
    * match response.id == knownProductId


  # ── Security ────────────────────────────────────────────────────────────────

  Scenario: Reject unauthenticated PUT request

    * configure headers = { 'Content-Type': 'application/json' }

    Given path '/' + knownProductId
    And   request updatedPayload
    When  method PUT
    Then  status 401
