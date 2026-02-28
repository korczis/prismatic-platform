# ADR-0021: LocalTunnel Integration for External Access

**Date:** 2024-01-09  
**Status:** Accepted  
**Context:** Development and Stakeholder Access  

## Context

Development and demonstration of Prismatic requires easy sharing with stakeholders, users, and collaborators. Currently, the system runs locally and isn't accessible externally without complex networking configuration.

## Decision

We will integrate LocalTunnel (or similar tunneling solution) as a Mix task for easy external access:

### 1. LocalTunnel Mix Task
- Create `mix tunnel.start` task for launching tunnel
- Support custom subdomains and ports
- Integrate with Phoenix server startup
- Add tunnel status to dashboard

### 2. Configuration
- Environment-based tunnel configuration
- Security considerations for external access
- SSL/HTTPS support through tunnel
- Rate limiting and access controls

### 3. Development Workflow
- Easy stakeholder demos: `mix tunnel.demo`
- Development sharing: `mix tunnel.dev`
- Testing external access: `mix tunnel.test`
- Integration with CI/CD for preview deployments

## Implementation

### Mix Tasks
```elixir
# lib/mix/tasks/tunnel.ex
defmodule Mix.Tasks.Tunnel.Start do
  def run(args) do
    # Start Phoenix server
    # Launch localtunnel with configuration
    # Display access URL
    # Monitor tunnel status
  end
end
```

### Dashboard Integration
- Show tunnel status and URLs
- Display connection metrics
- Add tunnel controls (start/stop/restart)

### Security Measures
- Basic authentication for external access
- Rate limiting on public endpoints
- Session management for external users
- Audit logging for external connections

## Consequences

### Positive
- Easy stakeholder access
- Simplified demos and sharing
- Better collaboration capabilities
- External testing opportunities

### Negative
- Security considerations
- Dependency on external service
- Potential performance impact
- Network reliability concerns

## Implementation Tasks

1. **Phase 1: Basic Tunnel**
   - Mix task creation
   - LocalTunnel integration
   - Basic configuration

2. **Phase 2: Dashboard Integration**
   - Status display
   - Connection metrics
   - Control interface

3. **Phase 3: Security & Polish**
   - Authentication layer
   - Rate limiting
   - Audit logging

## Compliance

- **ADR-0001**: Core system instructions followed
- **ADR-0002**: Alpine workflow - incremental implementation
- **ADR-0009**: Mix tasks use dot notation (tunnel.start, tunnel.demo)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
