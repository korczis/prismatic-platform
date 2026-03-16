# Features Module

## Platform Features

### OSINT Toolbox
- 127 self-registering OSINT adapters across 7 categories
- Czech (28), Global (84), Sanctions (3), EU (1), UK (1), US (1), Universal (2)
- LiveView UI at `/osint/toolbox` with real-time search and execution
- API at `/api/v1/osint/*` via PrismaticAPI auto-discovery

### Academy (Interactive Learning)
- 20 topic modules with self-registering metaprogramming architecture
- ETS-based TopicRegistry for sub-millisecond access
- Route: `/hub/academy` with filtering, pagination, interconnections
- Labs integration for interactive code execution

### Due Diligence
- Entity loading pipeline at `/hub/dd`
- Source group management with fetch/load/full pipeline
- Real-time PubSub streaming for pipeline status
- Route: `/hub/dd/pipeline`

### Perimeter EASM
- External Attack Surface Management at `/perimeter`
- NIS2/ZKB compliance scanning
- Security ratings and asset discovery

### API Gateway
- Auto-introspecting REST API at port 4004
- OpenAPI 3.0 specs at `/api/swaggerui`
- Self-registering endpoints from all umbrella apps

### Hawkeye (Visitor Intelligence)
- Visitor tracking and analytics at `/hawkeye`
- Session replay and behavioral analysis
