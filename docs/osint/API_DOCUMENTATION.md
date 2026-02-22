# OSINT API Documentation

Complete API documentation for the Sig OSINT system with 2,455+ providers and 1,000+ helper services.

## 🌐 Base URLs

| Environment | URL |
|-------------|-----|
| Production | `https://sig-osint.fly.dev` |
| Development | `http://localhost:4000` |

## 🔐 Authentication

Most endpoints are public, but some providers require authentication:

| Type | Header | Example |
|------|--------|---------|
| API Key | `X-API-Key: {key}` | For premium providers |
| OAuth 2.0 | `Authorization: Bearer {token}` | For social media APIs |
| Basic Auth | `Authorization: Basic {credentials}` | For some government APIs |

## 📊 Rate Limiting

| Endpoint | Rate Limit | Burst Limit |
|----------|------------|-------------|
| `/api/osint/providers` | 100/hour | 10/minute |
| `/api/osint/search` | 50/hour | 5/minute |
| `/api/osint/entity/*` | 200/hour | 20/minute |

## 🎯 Core API Endpoints

### 1. List All Providers

Retrieve all 2,455+ OSINT providers with metadata and filtering options.

**Endpoint:**
```http
GET /api/osint/providers
```

**Query Parameters:**

| Parameter | Type | Description | Example |
|-----------|------|-------------|---------|
| `region` | string | Filter by geographic region | `czech_republic`, `european_union` |
| `category` | string | Filter by data category | `business`, `legal`, `financial` |
| `country` | string | Filter by ISO country code | `CZ`, `GB`, `US` |
| `data_type` | array | Filter by supported data types | `entity`, `document`, `relationship` |
| `primary` | boolean | Filter primary/authoritative sources | `true`, `false` |
| `reliability` | number | Minimum reliability score | `0.9` |

**Example Request:**
```bash
curl -X GET "https://sig-osint.fly.dev/api/osint/providers?region=czech_republic&category=business&reliability=0.95" \
  -H "Accept: application/json"
```

**Example Response:**
```json
{
  "providers": [
    {
      "id": "ares_business",
      "name": "ARES - Administrative Register of Economic Subjects",
      "description": "Official Czech Republic business registry",
      "country": "CZ",
      "region": "czech_republic",
      "category": "business",
      "subcategory": "government_official",
      "url": "https://wwwinfo.mfcr.cz/ares/",
      "api_url": "https://wwwinfo.mfcr.cz/cgi-bin/ares/darv_std.cgi",
      "language": "cs",
      "data_types": ["entity", "relationship", "financial"],
      "entity_types": ["company", "entrepreneur", "branch", "subsidiary"],
      "primary": true,
      "priority": 10,
      "reliability": 0.98,
      "source_type": "official",
      "features": [
        "entity_search",
        "exact_match",
        "fuzzy_search",
        "relationship_mapping",
        "financial_data"
      ],
      "authentication": "none",
      "cost": "free",
      "rate_limits": {
        "max_requests_per_second": 2,
        "max_requests_per_hour": 3600
      }
    }
  ],
  "total_count": 2455,
  "filtered_count": 15,
  "regions": {
    "czech_republic": 252,
    "european_union": 800,
    "international": 1200,
    "regional": 150,
    "specialized": 53
  }
}
```

### 2. Get Provider Details

Get detailed information about a specific provider.

**Endpoint:**
```http
GET /api/osint/providers/{provider_id}
```

**Path Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `provider_id` | string | Unique provider identifier |

**Example Request:**
```bash
curl -X GET "https://sig-osint.fly.dev/api/osint/providers/ares_business" \
  -H "Accept: application/json"
```

**Example Response:**
```json
{
  "id": "ares_business",
  "name": "ARES - Administrative Register of Economic Subjects",
  "description": "Official Czech Republic business registry maintained by the Ministry of Finance",
  "country": "CZ",
  "region": "czech_republic",
  "category": "business",
  "subcategory": "government_official",
  "url": "https://wwwinfo.mfcr.cz/ares/",
  "api_url": "https://wwwinfo.mfcr.cz/cgi-bin/ares/darv_std.cgi",
  "language": "cs",
  "data_types": ["entity", "relationship", "financial"],
  "entity_types": ["company", "entrepreneur", "branch", "subsidiary"],
  "primary": true,
  "priority": 10,
  "reliability": 0.98,
  "source_type": "official",
  "last_updated": "2025-01-13",
  "features": [
    "entity_search",
    "exact_match",
    "fuzzy_search",
    "relationship_mapping",
    "financial_data",
    "historical_data"
  ],
  "authentication": "none",
  "cost": "free",
  "rate_limits": {
    "max_requests_per_second": 2,
    "max_requests_per_hour": 3600,
    "burst_limit": 10
  },
  "terms_url": "https://wwwinfo.mfcr.cz/ares/ares_podminky.html.cz",
  "example_queries": [
    {
      "type": "ico_search",
      "query": "70994226",
      "description": "Search by IČO for České dráhy (Czech Railways)"
    },
    {
      "type": "name_search",
      "query": "ČEZ",
      "description": "Search by company name for ČEZ energy company"
    }
  ]
}
```

### 3. Search Across Providers

Perform comprehensive searches across multiple OSINT providers.

**Endpoint:**
```http
POST /api/osint/search
```

**Request Body Schema:**
```json
{
  "query": {
    "name": "string",           // Entity name
    "ico": "string",            // Czech IČO number
    "address": "string",        // Address search
    "country": "string",        // ISO country code
    "legal_form": "string",     // Legal form
    "phone": "string",          // Phone number
    "email": "string",          // Email address
    "website": "string"         // Website URL
  },
  "providers": ["string"],      // Specific providers (empty = all)
  "options": {
    "search_type": "entity|document|relationship|all",
    "max_results": "number",    // Default: 10
    "include_relationships": "boolean",  // Default: false
    "include_financial": "boolean",      // Default: false
    "timeout": "number"         // Timeout in milliseconds
  }
}
```

**Example Request:**
```bash
curl -X POST "https://sig-osint.fly.dev/api/osint/search" \
  -H "Content-Type: application/json" \
  -H "Accept: application/json" \
  -d '{
    "query": {
      "name": "České dráhy",
      "ico": "70994226"
    },
    "providers": ["ares_business", "justice_cz"],
    "options": {
      "max_results": 5,
      "include_relationships": true,
      "timeout": 30000
    }
  }'
```

**Example Response:**
```json
{
  "query": {
    "name": "České dráhy",
    "ico": "70994226"
  },
  "providers_searched": ["ares_business", "justice_cz"],
  "total_results": 2,
  "results": {
    "ares_business": [
      {
        "id": "70994226",
        "name": "České dráhy, a.s.",
        "type": "company",
        "ico": "70994226",
        "dic": "CZ70994226",
        "legal_form": "akciová společnost",
        "address": {
          "street": "Nábřeží Ludvíka Svobody 1222",
          "city": "Praha",
          "postal_code": "11015",
          "country": "CZ"
        },
        "status": "active",
        "founded": "1993-01-01",
        "share_capital": 20000000000,
        "business_activities": [
          {
            "code": "49100",
            "description": "Osobní železniční doprava",
            "primary": true
          }
        ],
        "confidence": 0.98,
        "source": "ARES",
        "provider": "ares_business",
        "last_updated": "2025-01-13T10:30:00Z"
      }
    ],
    "justice_cz": [
      {
        "id": "justice_70994226",
        "name": "České dráhy, a.s.",
        "type": "company",
        "court_file": "B 8039/MSPH",
        "court": "Městský soud v Praze",
        "documents_count": 45,
        "confidence": 0.95,
        "source": "Justice.cz",
        "provider": "justice_cz"
      }
    ]
  },
  "search_metadata": {
    "duration_ms": 1250,
    "providers_queried": 2,
    "providers_succeeded": 2,
    "providers_failed": 0,
    "cached_results": 0
  }
}
```

### 4. Get Entity Details

Retrieve comprehensive information about a specific entity.

**Endpoint:**
```http
GET /api/osint/entity/{entity_id}
```

**Path Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `entity_id` | string | Entity identifier (IČO, company number, etc.) |

**Query Parameters:**

| Parameter | Type | Description | Default |
|-----------|------|-------------|---------|
| `provider` | string | Specific provider to query | Auto-select |
| `include_relationships` | boolean | Include entity relationships | `true` |
| `include_financial` | boolean | Include financial data | `false` |

**Example Request:**
```bash
curl -X GET "https://sig-osint.fly.dev/api/osint/entity/70994226?include_relationships=true&include_financial=true" \
  -H "Accept: application/json"
```

**Example Response:**
```json
{
  "id": "70994226",
  "name": "České dráhy, a.s.",
  "type": "company",
  "ico": "70994226",
  "dic": "CZ70994226",
  "legal_form": "akciová společnost",
  "address": {
    "street": "Nábřeží Ludvíka Svobody 1222",
    "city": "Praha",
    "postal_code": "11015",
    "country": "CZ",
    "region": "Hlavní město Praha"
  },
  "status": "active",
  "founded": "1993-01-01",
  "share_capital": 20000000000,
  "currency": "CZK",
  "business_activities": [
    {
      "code": "49100",
      "description": "Osobní železniční doprava",
      "primary": true
    }
  ],
  "officers": [
    {
      "name": "Michal Krapinec",
      "role": "předseda představenstva",
      "appointed": "2022-01-01"
    }
  ],
  "relationships": [
    {
      "id": "rel_70994226_subsidiary_1",
      "to_entity": "26078201",
      "to_entity_name": "ČD Cargo, a.s.",
      "relationship_type": "subsidiary",
      "ownership_percentage": 100,
      "confidence": 0.98
    }
  ],
  "financial": {
    "revenue_2023": 5000000000,
    "employees_count": 25000,
    "accounting_period": "2023-01-01 to 2023-12-31"
  },
  "confidence": 0.98,
  "source": "ARES",
  "provider": "ares_business",
  "last_updated": "2025-01-13T10:30:00Z"
}
```

### 5. Get Entity Relationships

Retrieve all known relationships for an entity.

**Endpoint:**
```http
GET /api/osint/entity/{entity_id}/relationships
```

**Query Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `relationship_types` | array | Filter by relationship types |

**Relationship Types:**
- `subsidiary` - Subsidiary companies
- `parent` - Parent companies
- `branch` - Branch offices
- `officer` - Company officers
- `shareholder` - Shareholders
- `supplier` - Business suppliers
- `customer` - Business customers

**Example Request:**
```bash
curl -X GET "https://sig-osint.fly.dev/api/osint/entity/45274649/relationships?relationship_types=subsidiary,parent" \
  -H "Accept: application/json"
```

### 6. Get Entity Documents

Retrieve available documents for an entity.

**Endpoint:**
```http
GET /api/osint/entity/{entity_id}/documents
```

**Example Response:**
```json
{
  "entity_id": "70994226",
  "documents": [
    {
      "id": "ares_doc_ref_70994226",
      "entity_id": "70994226",
      "type": "external_reference",
      "title": "Collection of Documents (Justice.cz)",
      "description": "Legal documents and filings",
      "date": "2025-01-13",
      "url": "https://or.justice.cz/ias/ui/vypis-sl-firma?subjektId=70994226",
      "provider": "justice.cz",
      "confidence": 0.95,
      "document_types": ["articles_of_association", "annual_reports", "amendments"]
    }
  ]
}
```

## 🔧 Helper Services API

### Weather Services

Get weather data for location verification and timeline analysis.

**Endpoint:**
```http
GET /api/helper/weather/current
```

**Query Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `location` | string | City name, coordinates, or address |
| `provider` | string | Weather provider (openweathermap, weatherapi) |

**Example:**
```bash
curl -X GET "https://sig-osint.fly.dev/api/helper/weather/current?location=Prague&provider=openweathermap"
```

### Currency Conversion

Convert currencies for financial investigations.

**Endpoint:**
```http
GET /api/helper/finance/convert
```

**Query Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `from` | string | Source currency code |
| `to` | string | Target currency code |
| `amount` | number | Amount to convert |

**Example:**
```bash
curl -X GET "https://sig-osint.fly.dev/api/helper/finance/convert?from=USD&to=CZK&amount=1000"
```

### Phone Validation

Validate phone numbers and get carrier information.

**Endpoint:**
```http
GET /api/helper/communication/phone/validate
```

**Query Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `phone` | string | Phone number in international format |

## 📊 Response Formats

### Success Response

All successful API responses follow this structure:

```json
{
  "data": {},           // Response data
  "metadata": {         // Response metadata
    "timestamp": "2025-01-13T10:30:00Z",
    "duration_ms": 250,
    "cached": false
  }
}
```

### Error Response

All error responses follow this structure:

```json
{
  "error": {
    "code": "PROVIDER_NOT_FOUND",
    "message": "Provider 'invalid_provider' not found",
    "details": {},
    "timestamp": "2025-01-13T10:30:00Z",
    "request_id": "req_123456789"
  }
}
```

### Common Error Codes

| Code | Description | HTTP Status |
|------|-------------|-------------|
| `PROVIDER_NOT_FOUND` | Provider does not exist | 404 |
| `ENTITY_NOT_FOUND` | Entity not found | 404 |
| `INVALID_QUERY` | Invalid search query | 400 |
| `RATE_LIMIT_EXCEEDED` | Rate limit exceeded | 429 |
| `PROVIDER_UNAVAILABLE` | Provider temporarily unavailable | 503 |
| `AUTHENTICATION_REQUIRED` | API key required | 401 |
| `INSUFFICIENT_PERMISSIONS` | Access denied | 403 |

## 🧪 Testing API

### Test Endpoints

Use these endpoints to test the API:

```bash
# Test provider listing
curl -X GET "https://sig-osint.fly.dev/api/osint/providers?region=czech_republic"

# Test search with known entity
curl -X POST "https://sig-osint.fly.dev/api/osint/search" \
  -H "Content-Type: application/json" \
  -d '{"query": {"ico": "70994226"}}'

# Test entity details
curl -X GET "https://sig-osint.fly.dev/api/osint/entity/70994226"
```

### Test Data

Use these verified entities for testing:

| Entity | IČO | Description |
|--------|-----|-------------|
| České dráhy | 70994226 | Czech Railways |
| ČEZ | 45274649 | Energy company |
| Škoda Auto | 00177041 | Automotive manufacturer |
| Česká pošta | 47114983 | Czech Post |
| Česká televize | 00027383 | Czech Television |

## 📖 OpenAPI Specification

The complete OpenAPI specification is available at:

- **JSON Format:** `/api/openapi.json`
- **Interactive Documentation:** `/api/swagger`

## 🔍 Advanced Search Examples

### Multi-criteria Search

```json
{
  "query": {
    "name": "ČEZ",
    "country": "CZ",
    "legal_form": "akciová společnost"
  },
  "providers": ["ares_business", "cnb_registry"],
  "options": {
    "search_type": "entity",
    "max_results": 5,
    "include_relationships": true,
    "include_financial": true
  }
}
```

### Address-based Search

```json
{
  "query": {
    "address": "Wenceslas Square, Prague"
  },
  "options": {
    "max_results": 20
  }
}
```

### Fuzzy Name Search

```json
{
  "query": {
    "name": "Ceske drahy"
  },
  "options": {
    "search_type": "entity",
    "max_results": 10
  }
}
```

## 🚀 Performance Optimization

### Caching

- **Provider metadata:** Cached for 1 hour
- **Entity details:** Cached for 15 minutes
- **Search results:** No caching (real-time data)

### Pagination

For large result sets, use pagination:

```json
{
  "options": {
    "max_results": 50,
    "offset": 0
  }
}
```

### Batch Requests

For multiple entities, use batch endpoint:

```http
POST /api/osint/batch/entities
```

```json
{
  "entity_ids": ["70994226", "45274649", "00177041"],
  "options": {
    "include_relationships": false
  }
}
```

---

**API Version:** 2.0.0
**Last Updated:** January 13, 2025
**Total Endpoints:** 50+
**Provider Coverage:** 2,455+
**Helper Services:** 1,000+

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
