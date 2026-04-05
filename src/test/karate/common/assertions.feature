# =============================================================================
# common/assertions.feature
#
# Purpose:
#   Centralized reusable assertions for product API responses.
#   Prevents assertion duplication across feature files.
#
# Design:
#   Each scenario is @ignore and called via karate.call() with a 'product'
#   variable in scope, e.g.:
#     * def product = response
#     * call read('classpath:common/assertions.feature@assertProductShape')
# =============================================================================

@ignore
Feature: Reusable assertion helpers

  # ── Product response schema validation ─────────────────────────────────────
  @assertProductShape
  Scenario: Assert complete product response shape

    * match product.id         == '#string'
    * match product.name       == '#string'
    * match product.category   == '#string'
    * match product.price      == '#number'
    * match product.stock      == '#number'
    * match product.active     == '#boolean'
    * match product.createdAt  == '#string'
    * match product.updatedAt  == '#string'

  # ── Minimal product shape (list items) ─────────────────────────────────────
  @assertProductSummary
  Scenario: Assert summary product shape (list view)

    * match product.id    == '#string'
    * match product.name  == '#string'
    * match product.price == '#number'

  # ── Pagination envelope ────────────────────────────────────────────────────
  @assertPaginationEnvelope
  Scenario: Assert paginated response envelope

    * match response.content       == '#array'
    * match response.totalElements == '#number'
    * match response.totalPages    == '#number'
    * match response.page          == '#number'
    * match response.size          == '#number'

  # ── Error response shape ───────────────────────────────────────────────────
  @assertErrorShape
  Scenario: Assert standard error response

    * match response.status    == '#number'
    * match response.error     == '#string'
    * match response.message   == '#string'
    * match response.timestamp == '#string'
    * match response.path      == '#string'
