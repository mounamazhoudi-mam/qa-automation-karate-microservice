# =============================================================================
# common/cleanup.feature
#
# Purpose:
#   Safe test data cleanup called after integration and E2E scenarios.
#   Accepts both 204 (deleted) and 404 (already gone) as valid outcomes.
#   This prevents cleanup failures from masking real test failures.
#
# Usage:
#   * call read('classpath:common/cleanup.feature') { productId: '#(createdId)' }
# =============================================================================

@ignore
Feature: Test data cleanup

  Scenario: Delete product by ID — tolerates already-deleted state

    * call read('classpath:common/headers.feature')

    Given url productsUrl + '/' + productId
    When  method DELETE

    # Both 204 (success) and 404 (already cleaned) are acceptable
    * def validCleanupStatuses = [204, 404]
    * assert validCleanupStatuses.indexOf(responseStatus) >= 0

    * karate.log('Cleanup complete for product ID:', productId, '— status:', responseStatus)
