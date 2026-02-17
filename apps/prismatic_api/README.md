# Prismatic API (`prismatic_api`)

## Abstract

Prismatic API is the central, unified GraphQL API for the entire Prismatic Platform. It serves as the primary public-facing contract, providing a consistent, strongly-typed, and discoverable interface for all platform capabilities. By leveraging GraphQL, the API empowers clients to request exactly the data they need, reducing over-fetching and providing a flexible and efficient gateway to the platform's distributed services.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

In a distributed, microservice-based architecture, providing a coherent and easy-to-use API is challenging. Multiple REST endpoints can lead to a fragmented developer experience, documentation drift, and inefficient data fetching patterns (either too much data, or too many round-trips). Prismatic API solves this by adopting modern API design principles:

- **GraphQL as a Query Language:** Clients can specify the exact shape of the data they require, allowing the API to evolve without breaking existing clients. It provides a single, self-documenting endpoint.
- **Schema-First Development:** The GraphQL schema is the contract. By defining the schema first, frontend and backend teams can work in parallel, and tooling can be used to generate documentation and validation logic automatically.
- **API Gateway Pattern:** Prismatic API acts as a single, intelligent entry point. It receives all client requests and delegates them to the appropriate downstream services (`prismatic_core`, `prismatic_storage`, etc.), abstracting the internal complexity of the system from the client.

### 1.2 Algorithmic Approach

- **Schema Stitching:** The master GraphQL schema is composed by "stitching" together smaller, domain-specific schema fragments provided by other applications within the umbrella project. This allows each application to define its own API surface area, which is then unified at the gateway.
- **Dataloader Pattern:** To solve the N+1 query problem common in graph-based APIs, the API uses the Dataloader pattern to batch and cache requests to downstream services within the scope of a single GraphQL query.

---

## 2. Architecture & Design

### 2.1 System Composition

Prismatic API is a Phoenix application that uses the Absinthe library to implement the GraphQL server. It resolves queries by communicating with other Prismatic applications.

```mermaid
graph TD
    subgraph Clients
        A[Web UI / CLI / External] -- GraphQL Query --> B[Phoenix Endpoint];
    end
    subgraph "Prismatic API"
        B -- Resolves --> C{Absinthe Schema};
        C -- Batches via --> D[Dataloader];
    end
    subgraph "Downstream Services"
        D -- Calls --> E[prismatic_core];
        D -- Calls --> F[prismatic_agents];
        D -- Calls --> G[prismatic_storage_*];
    end
```elixir

### 2.2 Schema Composition

The final schema is built at compile time, allowing for validation and optimization.

```elixir
/prismatic_api/lib/schema.ex
  - import_schema(PrismaticCore.Schema)
  - import_schema(PrismaticAgents.Schema)
  - import_schema(PrismaticStorage.Schema)
```text

---

## 3. Platform Integration

This application is deeply integrated into the Prismatic Platform ecosystem:

- **[Glossary (docs/PLATFORM_GLOSSARY.md)]**: Technical terminology used in this application is defined in the centralized platform glossary.
- **[Prismatic Academy (/academy)]**: Interactive learning paths and tutorials for this component are available in the Academy.
- **[Prismatic Labs (/labs)]**: Experimental configurations and stress-testing scenarios for this application can be launched in the Labs.
- **[Prismatic IDE (/ide)]**: Open this application's source code in the integrated development environment for live modification.

---

## 4. Implementation & Usage

### 4.1 Key Modules

- `PrismaticApi.Web.Router`: The Phoenix router, which defines the `/api` and `/graphiql` endpoints.
- `PrismaticApi.Schema`: The master Absinthe schema. It defines the top-level `query`, `mutation`, and `subscription` types and imports schema fragments from other apps.
- `PrismaticApi.Resolvers.*`: A set of resolver modules, organized by domain, that contain the logic for fetching data from downstream services.
- `PrismaticApi.Dataloader`: The implementation of the Dataloader pattern, which provides sources for batching requests to agents, storage, etc.

### 4.2 Example Queries

```graphql
# Fetch a specific agent and its recent activity
query getAgent($agentId: ID!) {
  agent(id: $agentId) {
    id
    name
    status
    activity(last: 10) {
      timestamp
      type
      details
    }
  }
}
```text

### 4.3 Configuration

```elixir
# config/config.exs
config :prismatic_api, PrismaticApi.Web.Endpoint,
  # The path for the main GraphQL endpoint
  graphql_path: "/api",
  # The path for the interactive GraphiQL UI
  graphiql_path: "/graphiql"
```

---

## 5. References

- [GraphQL Official Website](https://graphql.org/)
- [Absinthe: The GraphQL Toolkit for Elixir](https://hexdocs.pm/absinthe/overview.html)
- [Dataloader for Elixir](https://hexdocs.pm/dataloader/Dataloader.html)
- **[Back to Apps Overview](../README.md)**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
