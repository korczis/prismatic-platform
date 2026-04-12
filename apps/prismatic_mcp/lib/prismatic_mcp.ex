defmodule PrismaticMcp do
  @moduledoc """
  MCP (Model Context Protocol) Gateway for the Prismatic Platform.

  This umbrella app provides:

  - **Canonical Executor** (`Prismatic.MCP.Executor`) — unified tool execution pipeline
    with validation, authorization, timeout, telemetry, and structured result envelopes.
  - **Foundation 12 Toolset** (`Prismatic.MCP.Foundation`) — high-value AI-facing tools
    for platform introspection, development, session context, and agent discovery.
  - **Tool Registry** — unified registry collecting Foundation tools and 15+ legacy tool
    modules via `Prismatic.MCP.Executor.list_tools/0`.
  - **JSON-RPC 2.0 Server** (`Prismatic.MCP.Server`) — stdio transport for Claude Code.
  - **Blackboard** (`Prismatic.MCP.Blackboard`) — ETS-based shared memory with frames.
  - **Multi-agent Cooperation** (`PrismaticMcp.Cooperation`) — deterministic turn-taking.
  - **Infrastructure** — discovery, caching, routing, health monitoring, auto-boot.

  ## Quick Start

      # List available tools
      Prismatic.MCP.Executor.list_tools()

      # Execute a tool through the canonical pipeline
      {:ok, envelope} = Prismatic.MCP.Executor.execute("platform.describe", %{})
      envelope.data.name  # => "Prismatic Platform"

      # Get tool metadata
      {:ok, meta} = Prismatic.MCP.Executor.tool_metadata("runtime.health")
      meta.read_only?  # => true

  ## Architecture

  All tool invocations — whether from stdio (Claude Code), HTTP, or internal — pass
  through `Prismatic.MCP.Executor.execute/3`, which provides:

  1. Tool resolution from the unified registry
  2. Authorization checks (read-only vs mutating, auth scope)
  3. Input validation
  4. Timeout-bounded execution via `Task.async`
  5. Structured result envelopes with audit IDs
  6. Telemetry emission at `[:prismatic, :mcp, :executor, :start/:stop]`
  7. Audit logging
  """
end
