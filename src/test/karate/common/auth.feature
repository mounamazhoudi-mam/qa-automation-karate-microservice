# =============================================================================
# common/auth.feature
#
# Purpose:
#   Reusable authentication helper called via karate.call() from any feature.
#   Returns a bearer token to be injected into request headers.
#
# Design:
#   - Component tests pass a mock token directly (no HTTP call).
#   - Integration/E2E tests perform a real OAuth2 client_credentials flow.
#   - The caller decides which mode based on useMocks flag from karate-config.js.
#
# Usage:
#   * def auth = call read('classpath:common/auth.feature')
#   * def token = auth.token
# =============================================================================

@ignore
Feature: Authentication helper

  Scenario: Obtain access token

    # ── MOCK MODE (component tests / local) ──────────────────────────────────
    * if (useMocks) karate.set('token', 'mock-bearer-token-for-component-tests')

    # ── REAL MODE (integration / E2E) ────────────────────────────────────────
    * if (!useMocks) karate.call('classpath:common/auth-real.feature')
