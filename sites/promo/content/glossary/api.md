+++
title = "API"
weight = 40
[extra]
description = "Application Programming Interface - contract defining how software components communicate"
category = "architecture"
abbreviation = "API"
related_terms = ["openapi", "rest", "graphql", "phoenix", "plug", "json", "webhook", "websockets", "authentication", "rate-limiting", "middleware"]
+++

## Definition and Overview

An Application Programming Interface (API) is a formal contract that defines how software components communicate with each other. APIs specify the available operations, their input parameters, expected outputs, error conditions, and behavioral guarantees. By abstracting implementation details behind stable interfaces, APIs enable software composition -- building complex systems from independent, interchangeable components that can evolve independently.

APIs exist at every level of software architecture: programming language APIs define how functions and modules interact, library APIs define reusable functionality, operating system APIs provide access to hardware resources, and web APIs enable communication between distributed services over networks. The term has become most commonly associated with web APIs -- HTTP-based interfaces that allow different systems to exchange data and invoke operations across the internet.

Well-designed APIs embody the principle of information hiding: consumers need to know what an API does, not how it does it. This separation of concerns enables parallel development (teams can work on different components simultaneously), technology heterogeneity (different components can use different languages and frameworks), and independent deployment (components can be updated without coordinating with consumers, as long as the API contract is maintained).

## Technical Deep Dive

### API Architectural Styles

| Style | Transport | Data Format | Key Characteristics |
|-------|-----------|-------------|---------------------|
| **REST** | HTTP | JSON/XML | Resource-oriented, stateless, cacheable, uniform interface |
| **GraphQL** | HTTP | JSON | Query language, client-specified responses, single endpoint |
| **gRPC** | HTTP/2 | Protocol Buffers | Binary protocol, streaming, code generation |
| **WebSocket** | TCP | Any | Full-duplex, persistent connection, real-time |
| **Message Queue** | AMQP/MQTT | Any | Asynchronous, decoupled, reliable delivery |

### REST API Design Principles

REST (Representational State Transfer) remains the dominant style for web APIs:

- **Resources**: Every entity is a resource identified by a URI
- **HTTP Methods**: `GET` (read), `POST` (create), `PUT` (replace), `PATCH` (partial update), `DELETE` (remove)
- **Status Codes**: Standardized response codes (200 OK, 201 Created, 400 Bad Request, 404 Not Found, 500 Server Error)
- **Stateless**: Each request contains all information needed to process it
- **HATEOAS**: Responses include links to related resources and available actions

### API Specification Standards

Modern APIs use machine-readable specifications for documentation, code generation, and validation:

- **OpenAPI 3.0** (formerly Swagger): Industry standard for REST APIs
- **GraphQL SDL**: Schema Definition Language for GraphQL APIs
- **Protocol Buffers**: Interface description language for gRPC
- **AsyncAPI**: Specification for event-driven and message-based APIs

### API Security

API security encompasses authentication (verifying identity), authorization (verifying permissions), and transport security:

- **API Keys**: Simple token-based identification
- **OAuth 2.0 / OIDC**: Delegated authorization with token exchange
- **JWT**: Self-contained tokens with claims and signatures
- **mTLS**: Mutual TLS for service-to-service authentication
- **Rate Limiting**: Preventing abuse through request quotas

## Prismatic Platform Implementation

### Auto-Introspecting REST API

The Prismatic API (`prismatic_api` app, port 4004) uses a novel auto-introspection approach:

1. **Boot-time Scanning**: Discovers all public functions across `Prismatic*` facade modules
2. **Type Mapping**: Automatically converts Elixir `@spec` AST to OpenAPI JSON Schema
3. **Generic Dispatch**: Single controller resolves `{app, action}` to `module.function(args)`
4. **OpenApiSpex**: Full OpenAPI 3.0 specification with interactive SwaggerUI

This eliminates manual API definition -- adding a new public function to any Prismatic facade module automatically creates a new API endpoint with documentation.

### Key API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/v1/health` | GET | Health check with system metrics |
| `/api/v1/endpoints` | GET | List all discovered endpoints |
| `/api/v1/:app/:action` | GET/POST | Generic dispatch to any facade function |
| `/api/openapi` | GET | OpenAPI 3.0 JSON specification |
| `/api/swaggerui` | GET | Interactive API documentation |

### API Design Principles in Prismatic

- **Convention over Configuration**: Zero manual API definitions needed
- **Type Safety**: Elixir typespecs drive API validation
- **Versioning**: URL-based versioning (`/api/v1/`)
- **Error Handling**: Consistent `{:ok, result}` / `{:error, reason}` mapping to HTTP status codes
- **Documentation**: Auto-generated from code, always in sync

## Related Concepts

- [OpenAPI](@/glossary/openapi.md) -- Specification standard for REST APIs
- [Phoenix](@/glossary/phoenix.md) -- Web framework powering Prismatic APIs
- [GraphQL](@/glossary/graphql.md) -- Query language for APIs
- [Rate Limiting](@/glossary/rate-limiting.md) -- Request throttling for API protection
