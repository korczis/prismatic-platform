# Intelligence Live Modules - CLAUDE.md

## Overview

Intelligence-focused LiveView modules providing unified workflow orchestration and cross-system coordination.

## Modules

### FusionLive (`fusion_live.ex`)

**Route**: `/hub/intelligence/fusion` (inside `scope "/hub"`, live_session `:hub`,
pipeline `:secure_authenticated_browser`: a logged-in user is required; anonymous
requests are redirected to `/login`). `/intelligence/fusion` reaches only the router's
catch-all `/*path` route and answers 404 (GitLab #2133).
**Purpose**: Unified OSINT → DD → Academy workflow orchestration dashboard

**Features**:
- Entity input panel with 5 entity types (company, person, domain, ip, email)
- Real-time OSINT execution grid over the tools the ToolRegistry lists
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
2. **OSINT Execution** - Intelligence gathering across the OSINT tool catalogue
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
- OSINT Toolbox (self-registering tools, read through `ToolRegistry.Guard`)
- DD Pipeline (Client/Loader architecture)
- Academy (20 topics with metaprogramming)
- Cross-system PubSub coordination

**Usage** (in a `PrismaticWeb.ConnCase` test with `setup [:register_and_log_in_user]`):
```elixir
# Mount the LiveView
{:ok, view, html} = live(conn, ~p"/hub/intelligence/fusion")

# Select entity type
view |> element("button[phx-value-type='company']") |> render_click()

# Submit the entity form (selected by its phx-submit) to start the workflow
view |> element("form[phx-submit=start_workflow]") |> render_submit(%{
  "entity" => %{
    "name" => "Test Company",
    "domain" => "test.com",
    "registration_id" => "12345"
  }
})

# Workflow will automatically orchestrate across all systems
```

**Workflow rules** (GitLab #2133):
- A catalogue that is unavailable, or lists no tool for the selected entity type, refuses
  the workflow with the reason in `#fusion-error`; a catalogue that listed nothing is read
  again on submit.
- Every launched tool is listed as queued. DD enrichment starts once, when every launched
  tool has completed or failed; if every tool failed, the workflow stops and says so.
- DD and Academy events count only while that stage runs; one that arrives outside it
  (after a reset, a skipped DD stage or a finished stage) is dropped by an explicit
  `handle_info/2` clause with a debug log. Reset returns both stages to `:idle` and moves
  the PubSub subscriptions to the new session's topics.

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

`test/prismatic_web/live/intelligence/fusion_live_test.exs` drives the page through its
route as a logged-in user: route and redirect, entity types and form labels, validation
(shown in `#fusion-error`, because hub pages render the flash only in the static root
layout), start/pause/resume/reset/export, and OSINT execution events sent to the
LiveView. Workflows run against a `PrismaticWeb.ToolRegistryStub` registry listing two
company tools, with the `:fusion_tool_runner` application env set to a runner that only
reports which tools were launched; the tests send the execution events themselves.
Dormant and exiting ToolRegistry behaviour is in
`test/prismatic_web/live/dormant_tool_registry_live_test.exs`.

## Architecture Notes

The Intelligence Fusion MVP demonstrates the platform's unified approach to intelligence gathering by orchestrating three major systems in a single interface. It serves as both a practical tool for intelligence operations and a showcase of the platform's cross-system coordination capabilities.

The implementation uses mock tool execution for demonstration purposes, but the architecture is designed to integrate with actual OSINT tools, DD pipeline components, and Academy case generation systems.