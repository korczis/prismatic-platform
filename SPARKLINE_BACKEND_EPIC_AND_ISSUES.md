# SPARKLINE Backend MVP - GitLab Epic & Issues

## EPIC: SPARKLINE Epistemic Virality Engine - Backend MVP

**Title**: SPARKLINE Backend MVP - Standalone Epistemic Analysis Service

**Description**:
Build a standalone Elixir application providing epistemic analysis of social media content (text/images) to predict virality patterns. Service operates independently from AIAD platform with HTTP-only integration, offering both deterministic (Lite) and AI-powered (Pro) analysis modes. Core capabilities include weak signal detection, evidence aggregation, user authentication, quota management, and Dodo Payments integration.

---

## ISSUES

### 1. Foundation - Phoenix Application Bootstrap
**Objective**: Create standalone Phoenix application skeleton
**Scope**:
- Initialize new Phoenix app (NOT umbrella)
- Configure mix.exs with required dependencies
- Setup basic supervision tree
- Configure environments (dev/test/prod)
**Definition of Done**: Application starts, passes default tests, deployable structure

### 2. Foundation - PostgreSQL Schema Design
**Objective**: Design and implement core database schema
**Scope**:
- Users table with auth fields
- Analysis requests table
- Platform profiles table
- Quota tracking tables
- Billing events table
**Definition of Done**: Migrations created, indexes optimized, foreign keys enforced

### 3. Foundation - Deployment Configuration
**Objective**: Setup Fly.io deployment pipeline
**Scope**:
- Dockerfile configuration
- fly.toml with health checks
- Environment variable management
- GitHub Actions CI/CD workflow
**Definition of Done**: Successful deployment to staging environment

### 4. API - REST Endpoint Structure
**Objective**: Implement versioned REST API skeleton
**Scope**:
- /api/v1 namespace routing
- Request/response middleware
- Error formatting standards
- API versioning strategy
**Definition of Done**: API responds with proper versioning headers, error formats consistent

### 5. API - Analysis Request Contract
**Objective**: Define analysis request/response schemas
**Scope**:
- POST /api/v1/analyze endpoint structure
- Request validation schemas (text, image URLs)
- Response format (scores, signals, evidence)
- Platform-specific field mappings
**Definition of Done**: OpenAPI schema documented, request validation working

### 6. Auth - User Registration System
**Objective**: Implement user account creation
**Scope**:
- User registration endpoint
- Email/password validation
- Account activation flow
- Unique constraint enforcement
**Definition of Done**: Users can register, receive activation email, activate account

### 7. Auth - JWT Authentication
**Objective**: Implement token-based authentication
**Scope**:
- Login endpoint with JWT generation
- Token refresh mechanism
- Token validation middleware
- Revocation support
**Definition of Done**: Protected endpoints require valid JWT, tokens expire/refresh properly

### 8. Auth - API Key Management
**Objective**: Implement API key system for programmatic access
**Scope**:
- API key generation per user
- Key rotation support
- Usage tracking per key
- Key activation/deactivation
**Definition of Done**: Users can generate/rotate API keys, requests authenticated via keys

### 9. Engine - Platform Profile Schemas
**Objective**: Define platform-specific content structures
**Scope**:
- Instagram post/reel/story schemas
- LinkedIn post/article schemas
- X (Twitter) tweet/thread schemas
- TikTok video metadata schemas
**Definition of Done**: All platform content types mapped to internal schemas

### 10. Engine - Lite Mode Analyzer
**Objective**: Implement deterministic analysis engine
**Scope**:
- Pattern matching algorithms
- Hashtag/mention extraction
- Engagement prediction formulas
- Timing optimization rules
**Definition of Done**: Deterministic analysis returns consistent scores without AI

### 11. Engine - Weak Signal Detector
**Objective**: Implement weak signal identification system
**Scope**:
- Signal taxonomy definition
- Pattern recognition logic
- Confidence scoring
- Signal persistence/tracking
**Definition of Done**: System identifies and tracks weak signals across analyses

### 12. Engine - Evidence Aggregator
**Objective**: Build evidence accumulation system
**Scope**:
- Evidence storage schema
- Aggregation algorithms
- Confidence calculation
- Contradiction handling
**Definition of Done**: Evidence accumulates across analyses, contradictions tracked

### 13. Engine - Pro Mode Claude Integration
**Objective**: Integrate Claude API for advanced analysis
**Scope**:
- Claude client configuration
- Prompt engineering for analysis
- Response parsing/validation
- Error handling/fallbacks
**Definition of Done**: Pro mode successfully calls Claude, parses responses, handles failures

### 14. Engine - Rate Limiting System
**Objective**: Implement request throttling
**Scope**:
- Per-user rate limits
- Per-endpoint limits
- Rate limit headers
- Quota bucket implementation
**Definition of Done**: Requests throttled per configuration, proper headers returned

### 15. Billing - Quota Management
**Objective**: Implement usage quota system
**Scope**:
- Monthly quota allocation
- Usage tracking (Lite vs Pro)
- Quota reset scheduling
- Overage handling
**Definition of Done**: Quotas tracked accurately, reset monthly, overages blocked

### 16. Billing - Dodo Payments Integration
**Objective**: Integrate Dodo payment processing
**Scope**:
- Customer creation API
- Subscription management
- Payment method storage
- Webhook event handling
**Definition of Done**: Users can subscribe, payments processed, webhooks update status

### 17. Billing - Usage Metering
**Objective**: Track billable usage events
**Scope**:
- Analysis request logging
- Claude API call tracking
- Storage usage calculation
- Usage aggregation queries
**Definition of Done**: All billable events tracked, queryable for billing period

### 18. Integration - AIAD Event Contracts
**Objective**: Define schema-only event contracts with AIAD
**Scope**:
- Analysis completed events
- User lifecycle events
- Billing state changes
- Event schema versioning
**Definition of Done**: Event schemas documented, versioned, no code dependencies

### 19. Integration - AIAD HTTP Client
**Objective**: Build HTTP client for AIAD consumption
**Scope**:
- Service discovery configuration
- Request authentication
- Response caching strategy
- Circuit breaker implementation
**Definition of Done**: AIAD can consume SPARKLINE via HTTP only, failures handled

### 20. Testing - Integration Test Suite
**Objective**: Comprehensive integration testing
**Scope**:
- API endpoint testing
- Auth flow testing
- Platform analysis testing
- Billing scenario testing
**Definition of Done**: 80%+ code coverage, all critical paths tested

### 21. Testing - Load Testing Infrastructure
**Objective**: Performance validation under load
**Scope**:
- K6 test scenarios
- Baseline performance metrics
- Bottleneck identification
- Database query optimization
**Definition of Done**: System handles 100 req/sec, p99 latency under 500ms

### 22. Operations - Monitoring & Observability
**Objective**: Production monitoring setup
**Scope**:
- Application metrics (Telemetry)
- Error tracking (Sentry)
- Log aggregation
- Health check endpoints
**Definition of Done**: Dashboards configured, alerts firing, logs searchable

---

## Technical Notes

- **Database**: Single PostgreSQL instance, no sharing with AIAD
- **Authentication**: JWT for users, API keys for programmatic access
- **Billing**: Dodo Payments only (no Stripe integration)
- **AI Integration**: Max 1 Claude API call per Pro analysis request
- **Deployment**: Standalone Fly.io application
- **Integration**: AIAD consumes via HTTP API only, no code imports

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
