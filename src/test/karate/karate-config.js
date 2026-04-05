/**
 * karate-config.js
 *
 * Central configuration for the Karate test framework.
 * Environment: -Dkarate.env=local | dev | test
 *
 * Mock server integration:
 *   When running component tests, MockServerManager starts an in-process
 *   Karate mock server and publishes its port to System properties.
 *   This config detects that port and overrides baseUrl to point to
 *   the mock — achieving 100% isolation with zero network dependency.
 */
function fn() {

  var env = karate.env || 'local';
  karate.log('[karate-config] Active environment:', env);

  var config = {
    env: env,
    connectTimeout:  10000,
    readTimeout:     30000,
    defaultPageSize: 20,
    defaultPage:     0,
    testDataPrefix:  'KARATE_TEST_'
  };

  // ── Environment-specific settings ────────────────────────────────────────────
  if (env === 'local') {
    config.baseUrl      = 'http://localhost:8080';
    config.authUrl      = 'http://localhost:9090/auth/token';
    config.clientId     = 'local-client';
    config.clientSecret = 'local-secret';
    config.adminApiKey  = 'local-admin-key';
    config.useMocks     = true;

  } else if (env === 'dev') {
    config.baseUrl      = 'https://api-dev.products.internal';
    config.authUrl      = 'https://auth-dev.internal/token';
    config.clientId     = karate.properties['dev.client.id']     || karate.env('DEV_CLIENT_ID');
    config.clientSecret = karate.properties['dev.client.secret'] || karate.env('DEV_CLIENT_SECRET');
    config.adminApiKey  = karate.env('DEV_ADMIN_API_KEY');
    config.useMocks     = false;

  } else if (env === 'test') {
    config.baseUrl      = 'https://api-test.products.internal';
    config.authUrl      = 'https://auth-test.internal/token';
    config.clientId     = karate.properties['test.client.id']     || karate.env('TEST_CLIENT_ID');
    config.clientSecret = karate.properties['test.client.secret'] || karate.env('TEST_CLIENT_SECRET');
    config.adminApiKey  = karate.env('TEST_ADMIN_API_KEY');
    config.useMocks     = false;

  } else {
    throw new Error('Unknown karate.env: ' + env + '. Supported: local | dev | test');
  }

  // ── Mock server override ──────────────────────────────────────────────────────
  // If MockServerManager started an in-process mock, redirect ALL traffic there.
  // This overrides baseUrl regardless of environment — component tests always
  // hit the mock, never a real service.
  var mockPort = karate.properties['mock.server.port'];
  if (mockPort) {
    config.baseUrl  = 'http://localhost:' + mockPort;
    config.useMocks = true;
    karate.log('[karate-config] Mock server detected on port', mockPort, '— redirecting all traffic');
  }

  // ── Global Karate settings ────────────────────────────────────────────────────
  karate.configure('connectTimeout', config.connectTimeout);
  karate.configure('readTimeout',    config.readTimeout);
  if (env !== 'test') karate.configure('ssl', true);
  karate.configure('logPrettyRequest',  true);
  karate.configure('logPrettyResponse', true);

  // ── Derived endpoints ─────────────────────────────────────────────────────────
  config.productsUrl = config.baseUrl + '/api/v1/products';

  // ── Common headers ────────────────────────────────────────────────────────────
  config.commonHeaders = {
    'Content-Type':    'application/json',
    'Accept':          'application/json',
    'X-Correlation-Id': 'karate-' + java.util.UUID.randomUUID()
  };

  // ── Retry (real environments only) ────────────────────────────────────────────
  if (!config.useMocks) {
    karate.configure('retry', { count: 3, interval: 2000 });
  }

  // ── Unique suffix (parallel-safe test data naming) ────────────────────────────
  config.uniqueSuffix = function() {
    return '_' + java.lang.System.currentTimeMillis() +
           '_'  + Math.floor(Math.random() * 9000 + 1000);
  };

  // ── Contract schema ───────────────────────────────────────────────────────────
  config.productSchema = read('classpath:schemas/product-schema.json');

  return config;
}
