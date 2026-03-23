# Intelligence Live Modules - CLAUDE.md

## Overview

Intelligence-focused LiveView modules providing unified workflow orchestration and cross-system coordination.

## Modules

### FusionLive (`fusion_live.ex`)

**Route**: `/intelligence/fusion`
**Purpose**: Unified OSINT → DD → Academy workflow orchestration dashboard

**Features**:
- Entity input panel with 5 entity types (company, person, domain, ip, email)
- Real-time OSINT execution grid with 157 tools
- DD pipeline integration with entity enrichment
- Academy case generation from findings
- Evidence chain visualization
- Cross-system session coordination
- Real-time PubSub updates

**PubSub Topics**:
- `"intelligence:fusion:#{session_id}"` - Workflow coordination events
- `"osint:execution:#{session_id}"` - OSINT tool progress updates
- `"dd:pipeline:#{session_id}"` - DD entity loading events
- `"academy:generation:#{session_id}"` - Academy case generation events

**Entity Types**:
- **Company**: name, domain, registration_id
- **Person**: name, email, phone
- **Domain**: domain, subdomain
- **IP**: ip_address, cidr
- **Email**: email_address, domain

**Workflow Stages**:
1. **Entity Input** - Define target entity and scope
2. **OSINT Execution** - Intelligence gathering across 157 tools
3. **DD Enrichment** - Entity loading and data normalization
4. **Academy Analysis** - Case generation and learning creation
5. **Evidence Synthesis** - Cross-system findings integration

**Real-time Features**:
- Live progress tracking across all systems
- Tool execution status monitoring
- Evidence chain building
- Session state management
- Export capabilities

**Integration**:
- OSINT Toolbox (127 self-registering tools)
- DD Pipeline (Client/Loader architecture)
- Academy (20 topics with metaprogramming)
- Cross-system PubSub coordination

**Usage**:
```elixir
# Mount the LiveView
{:ok, view, html} = live(conn, ~p"/intelligence/fusion")

# Select entity type
view |> element("button[phx-value-type='company']") |> render_click()

# Submit entity form to start workflow
view |> element("form") |> render_submit(%{
  "entity" => %{
    "name" => "Test Company",
    "domain" => "test.com",
    "registration_id" => "12345"
  }
})

# Workflow will automatically orchestrate across all systems
```

**State Management**:
- Session-based workflow tracking
- Cross-system state synchronization
- Evidence chain persistence
- Real-time progress metrics
- Error handling and recovery

**UI Components**:
- Entity type selection grid
- Dynamic form generation
- Progress visualization
- Status indicators
- Evidence timeline
- Session controls

## Testing

Comprehensive test suite in `test/prismatic_web/live/intelligence/fusion_live_test.exs` covering:
- LiveView mounting and rendering
- Entity type selection and form validation
- Workflow coordination (start, pause, resume, reset)
- Real-time PubSub message handling
- Cross-system integration scenarios
- Error handling and edge cases

## Architecture Notes

The Intelligence Fusion MVP demonstrates the platform's unified approach to intelligence gathering by orchestrating three major systems in a single interface. It serves as both a practical tool for intelligence operations and a showcase of the platform's cross-system coordination capabilities.

The implementation uses mock tool execution for demonstration purposes, but the architecture is designed to integrate with actual OSINT tools, DD pipeline components, and Academy case generation systems.