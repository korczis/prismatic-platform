# Should I Use REST API or GraphQL with Prismatic?

Prismatic exposes both REST and GraphQL APIs, each optimized for different use cases:

**REST API (Recommended for most integrations)**:
- Simple resource-centric access (GET /api/v1/companies/{ico}, POST /api/v1/investigations)
- Stateless, cacheable queries
- Works well for integrating with external compliance platforms, risk dashboards, or third-party systems
- Lower learning curve for teams already using REST
- Reduces over-fetching in bandwidth-constrained environments

**GraphQL API (Recommended for complex topology queries)**:
- Unified query language for traversing network structures
- Client specifies exactly which fields and relationships to fetch, eliminating over-fetching
- Enables complex topology queries: "Get company, all shareholders, their beneficial owners, and their regulatory exposures" in a single query
- Better for frontend applications building dynamic network visualizations
- Powerful for ad-hoc investigator queries

**Prismatic pattern**:
- **Compliance systems integrating Prismatic**: Use REST API. Query `/api/v1/companies/{ico}/sanctions-risk`, get structured response with confidence intervals. Easy to webhook into existing systems.
- **Investigation team building custom visualizations**: Use GraphQL. Query topology with specific relationship types, depth limits, and credibility filters — exact shape of data needed.
- **Standing monitoring systems**: Use REST API for periodic checks; use WebSocket subscriptions for real-time updates.

**API specification**: Both are OpenAPI (REST) and GraphQL SDL documented with Prismatic's exact schema. All endpoints require authentication via JWT tokens; all responses include source citations and confidence metadata.

**Example REST query**:
```bash
GET /api/v1/companies/12345678/ownership-graph?depth=3
```

**Example GraphQL query**:
```graphql
query {
  company(ico: "12345678") {
    name
    shareholders(depth: 3) {
      name credibility
      relationships { type stake }
    }
  }
}
```

**Further reading**: [API Documentation](/api/) | [Architecture](/architecture/)