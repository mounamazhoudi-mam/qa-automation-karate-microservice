# =============================================================================
# common/auth-real.feature
#
# Purpose:
#   Performs a real OAuth2 client_credentials token request.
#   Called by auth.feature when useMocks = false.
#
# Design decisions:
#   - Credentials sourced from karate-config.js (never hard-coded).
#   - Token is validated on receipt (status 200, token not null).
#   - Returned as 'token' variable for the calling feature.
# =============================================================================

@ignore
Feature: Real OAuth2 token retrieval

  Scenario: Obtain bearer token via client_credentials

    Given url authUrl
    And header Content-Type = 'application/x-www-form-urlencoded'
    And request 'grant_type=client_credentials&client_id=' + clientId + '&client_secret=' + clientSecret
    When method POST
    Then status 200

    * match response.access_token != null
    * def token = response.access_token

    * karate.log('Token obtained successfully for env:', env)
