# =============================================================================
# common/headers.feature
#
# Purpose:
#   Centralizes header configuration for all API requests.
#   Merges common headers with the Authorization token.
#
# Usage:
#   * call read('classpath:common/headers.feature')
#   All subsequent requests in the calling feature inherit these headers.
# =============================================================================

@ignore
Feature: Common request headers

  Scenario: Configure headers for authenticated requests

    * def auth   = call read('classpath:common/auth.feature')
    * def token  = auth.token

    * configure headers =
      """
      {
        "Content-Type":     "application/json",
        "Accept":           "application/json",
        "Authorization":    "Bearer #(token)",
        "X-Correlation-Id": "#(java.util.UUID.randomUUID())"
      }
      """
