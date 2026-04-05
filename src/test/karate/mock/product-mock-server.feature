# =============================================================================
# mock/product-mock-server.feature
#
# Purpose:
#   In-process HTTP mock server that simulates the Product Catalog Microservice.
#   Used by component tests to achieve 100% isolation — no real service,
#   no network, no database, no external dependencies of any kind.
#
# How it works:
#   Karate's mock server intercepts HTTP requests matching defined patterns
#   and returns configured responses. The server runs in the same JVM as
#   the tests — latency is sub-millisecond, behavior is deterministic.
#
# Design decisions:
#   - State is managed in-memory via a 'db' map (simulates a DB)
#   - UUIDs are generated server-side to mimic real service behavior
#   - Error responses match the real service's error contract exactly
#   - 'afterScenario' is not needed — state resets per test run
#
# Activation:
#   MockServerRunner starts this feature before component tests run.
#   Component tests point to http://localhost:${mockPort} via karate-config.js
# =============================================================================

Feature: Product Catalog Mock Server

  Background:
    # In-memory product store — simulates a database
    * def db = {}

    # Shared fixture used by read/update/delete scenarios
    * def fixtureId = 'prod-fixture-001'
    * def fixtureProduct =
      """
      {
        "id":          "#(fixtureId)",
        "name":        "Fixture Keyboard",
        "category":    "ELECTRONICS",
        "description": "Pre-loaded test fixture",
        "price":       49.99,
        "stock":       10,
        "active":      true,
        "tags":        ["keyboard"],
        "createdAt":   "2024-01-01T00:00:00Z",
        "updatedAt":   "2024-01-01T00:00:00Z"
      }
      """
    * eval db[fixtureId] = fixtureProduct


  # ── Authentication Guard ─────────────────────────────────────────────────────
  # Applied to every request before method-specific handlers

  * def isAuthenticated =
    """
    function(req) {
      var authHeader = req.header('Authorization');
      if (!authHeader || !authHeader.startsWith('Bearer ')) return false;
      var token = authHeader.substring(7);
      // Accept mock token and any non-empty, non-'invalid' token
      return token === 'mock-bearer-token-for-component-tests'
          || (token.length > 10 && !token.includes('invalid') && !token.includes('expired'));
    }
    """

  * def unauthorizedResponse =
    """
    {
      "status":    401,
      "error":     "Unauthorized",
      "message":   "Missing or invalid Authorization header",
      "timestamp": "2024-01-01T00:00:00Z",
      "path":      "#ignore"
    }
    """

  * def forbiddenResponse =
    """
    {
      "status":    403,
      "error":     "Forbidden",
      "message":   "Insufficient scope for this operation",
      "timestamp": "2024-01-01T00:00:00Z",
      "path":      "#ignore"
    }
    """


  # ══════════════════════════════════════════════════════════════════════════════
  # POST /api/v1/products — Create product
  # ══════════════════════════════════════════════════════════════════════════════
  Scenario: pathMatches('/api/v1/products') && methodIs('post')

    # Auth guard
    * if (!isAuthenticated(request)) karate.abort()
    * def responseStatus = isAuthenticated(request) ? 201 : 401
    * if (!isAuthenticated(request)) def response = unauthorizedResponse

    # Validate required fields
    * def name     = request.body.name
    * def category = request.body.category
    * def price    = request.body.price

    * def validCategories = ['ELECTRONICS', 'ACCESSORIES', 'CLOTHING', 'FOOD', 'SOFTWARE']
    * def isCategoryValid = validCategories.indexOf(category) >= 0

    # Return 400 if required fields missing or invalid
    * def missingName  = !name || name.length == 0
    * def missingPrice = price == null || price == undefined
    * def invalidPrice = price != null && price <= 0
    * def invalidCat   = category && !isCategoryValid

    * def isInvalid = missingName || missingPrice || invalidPrice || invalidCat

    * if (isInvalid) def responseStatus = 400
    * if (missingName)  def response = { status: 400, error: 'Bad Request', message: 'name is required', timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products' }
    * if (missingPrice) def response = { status: 400, error: 'Bad Request', message: 'price is required', timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products' }
    * if (invalidPrice) def response = { status: 400, error: 'Bad Request', message: 'price must be greater than 0', timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products' }
    * if (invalidCat)   def response = { status: 400, error: 'Bad Request', message: 'category is not valid', timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products' }

    # Create product if valid
    * if (!isInvalid && isAuthenticated(request)) karate.set('newId', java.util.UUID.randomUUID() + '')
    * if (!isInvalid && isAuthenticated(request)) karate.set('now', java.time.Instant.now() + '')

    * if (!isInvalid && isAuthenticated(request)) def created =
      """
      {
        "id":          "#(newId)",
        "name":        "#(request.body.name)",
        "category":    "#(request.body.category)",
        "description": "#(request.body.description || '')",
        "price":       #(request.body.price),
        "stock":       #(request.body.stock || 0),
        "active":      #(request.body.active != null ? request.body.active : true),
        "tags":        [],
        "createdAt":   "#(now)",
        "updatedAt":   "#(now)"
      }
      """

    * if (!isInvalid && isAuthenticated(request)) eval db[newId] = created
    * if (!isInvalid && isAuthenticated(request)) def response = created
    * if (!isInvalid && isAuthenticated(request)) def responseHeaders = { 'Location': '/api/v1/products/' + newId, 'Content-Type': 'application/json' }


  # ══════════════════════════════════════════════════════════════════════════════
  # GET /api/v1/products — List products
  # ══════════════════════════════════════════════════════════════════════════════
  Scenario: pathMatches('/api/v1/products') && methodIs('get')

    * if (!isAuthenticated(request)) def responseStatus = 401
    * if (!isAuthenticated(request)) def response = unauthorizedResponse

    * if (isAuthenticated(request)) def allProducts = karate.toList(db)
    * if (isAuthenticated(request)) def filteredProducts = allProducts.filter(function(p){ return p != null })

    # Apply category filter if provided
    * def categoryFilter = request.param('category')
    * if (isAuthenticated(request) && categoryFilter) def filteredProducts = filteredProducts.filter(function(p){ return p.category == categoryFilter })

    # Apply active filter if provided
    * def activeFilter = request.param('active')
    * if (isAuthenticated(request) && activeFilter == 'true')  def filteredProducts = filteredProducts.filter(function(p){ return p.active == true })
    * if (isAuthenticated(request) && activeFilter == 'false') def filteredProducts = filteredProducts.filter(function(p){ return p.active == false })

    * if (isAuthenticated(request)) def response =
      """
      {
        "content":       #(filteredProducts),
        "totalElements": #(filteredProducts.length),
        "totalPages":    1,
        "page":          0,
        "size":          20
      }
      """
    * if (isAuthenticated(request)) def responseStatus = 200
    * if (isAuthenticated(request)) def responseHeaders = { 'Content-Type': 'application/json' }


  # ══════════════════════════════════════════════════════════════════════════════
  # GET /api/v1/products/{id} — Get by ID
  # ══════════════════════════════════════════════════════════════════════════════
  Scenario: pathMatches('/api/v1/products/{id}') && methodIs('get')

    * if (!isAuthenticated(request)) def responseStatus = 401
    * if (!isAuthenticated(request)) def response = unauthorizedResponse

    * def id = pathParams.id
    * def found = db[id]

    * if (isAuthenticated(request) && found)  def response = found
    * if (isAuthenticated(request) && found)  def responseStatus = 200
    * if (isAuthenticated(request) && !found) def responseStatus = 404
    * if (isAuthenticated(request) && !found) def response =
      """
      {
        "status":    404,
        "error":     "Not Found",
        "message":   "Product not found: #(id)",
        "timestamp": "2024-01-01T00:00:00Z",
        "path":      "/api/v1/products/#(id)"
      }
      """
    * def responseHeaders = { 'Content-Type': 'application/json' }


  # ══════════════════════════════════════════════════════════════════════════════
  # PUT /api/v1/products/{id} — Full update
  # ══════════════════════════════════════════════════════════════════════════════
  Scenario: pathMatches('/api/v1/products/{id}') && methodIs('put')

    * if (!isAuthenticated(request)) def responseStatus = 401
    * if (!isAuthenticated(request)) def response = unauthorizedResponse

    * def id = pathParams.id
    * def existing = db[id]

    * if (isAuthenticated(request) && !existing) def responseStatus = 404
    * if (isAuthenticated(request) && !existing) def response = { status: 404, error: 'Not Found', message: 'Product not found: ' + id, timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products/' + id }

    * def nameOk = request.body.name && request.body.name.length > 0
    * if (isAuthenticated(request) && existing && !nameOk) def responseStatus = 400
    * if (isAuthenticated(request) && existing && !nameOk) def response = { status: 400, error: 'Bad Request', message: 'name is required', timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products/' + id }

    * if (isAuthenticated(request) && existing && nameOk) def updated =
      """
      {
        "id":          "#(existing.id)",
        "name":        "#(request.body.name)",
        "category":    "#(request.body.category || existing.category)",
        "description": "#(request.body.description || '')",
        "price":       #(request.body.price || existing.price),
        "stock":       #(request.body.stock != null ? request.body.stock : existing.stock),
        "active":      #(request.body.active != null ? request.body.active : existing.active),
        "tags":        [],
        "createdAt":   "#(existing.createdAt)",
        "updatedAt":   "#(java.time.Instant.now())"
      }
      """
    * if (isAuthenticated(request) && existing && nameOk) eval db[id] = updated
    * if (isAuthenticated(request) && existing && nameOk) def response = updated
    * if (isAuthenticated(request) && existing && nameOk) def responseStatus = 200
    * def responseHeaders = { 'Content-Type': 'application/json' }


  # ══════════════════════════════════════════════════════════════════════════════
  # PATCH /api/v1/products/{id} — Partial update
  # ══════════════════════════════════════════════════════════════════════════════
  Scenario: pathMatches('/api/v1/products/{id}') && methodIs('patch')

    * if (!isAuthenticated(request)) def responseStatus = 401
    * if (!isAuthenticated(request)) def response = unauthorizedResponse

    * def id = pathParams.id
    * def existing = db[id]

    * if (isAuthenticated(request) && !existing) def responseStatus = 404
    * if (isAuthenticated(request) && !existing) def response = { status: 404, error: 'Not Found', message: 'Product not found: ' + id, timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products/' + id }

    * def newPrice = request.body.price
    * def invalidPatchPrice = newPrice != null && newPrice <= 0
    * if (isAuthenticated(request) && existing && invalidPatchPrice) def responseStatus = 400
    * if (isAuthenticated(request) && existing && invalidPatchPrice) def response = { status: 400, error: 'Bad Request', message: 'price must be greater than 0', timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products/' + id }

    * if (isAuthenticated(request) && existing && !invalidPatchPrice) def patched = karate.merge(existing, request.body)
    * if (isAuthenticated(request) && existing && !invalidPatchPrice) eval patched.id = existing.id
    * if (isAuthenticated(request) && existing && !invalidPatchPrice) eval patched.createdAt = existing.createdAt
    * if (isAuthenticated(request) && existing && !invalidPatchPrice) eval patched.updatedAt = java.time.Instant.now() + ''
    * if (isAuthenticated(request) && existing && !invalidPatchPrice) eval db[id] = patched
    * if (isAuthenticated(request) && existing && !invalidPatchPrice) def response = patched
    * if (isAuthenticated(request) && existing && !invalidPatchPrice) def responseStatus = 200
    * def responseHeaders = { 'Content-Type': 'application/json' }


  # ══════════════════════════════════════════════════════════════════════════════
  # DELETE /api/v1/products/{id} — Delete
  # ══════════════════════════════════════════════════════════════════════════════
  Scenario: pathMatches('/api/v1/products/{id}') && methodIs('delete')

    * if (!isAuthenticated(request)) def responseStatus = 401
    * if (!isAuthenticated(request)) def response = unauthorizedResponse

    * def id = pathParams.id
    * def existing = db[id]

    * if (isAuthenticated(request) && !existing) def responseStatus = 404
    * if (isAuthenticated(request) && !existing) def response = { status: 404, error: 'Not Found', message: 'Product not found: ' + id, timestamp: '2024-01-01T00:00:00Z', path: '/api/v1/products/' + id }

    * if (isAuthenticated(request) && existing) eval karate.remove('db', id)
    * if (isAuthenticated(request) && existing) def responseStatus = 204
    * if (isAuthenticated(request) && existing) def response = ''
