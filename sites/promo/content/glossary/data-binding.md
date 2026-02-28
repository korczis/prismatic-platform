+++
title = "Data Binding"
weight = 50

[extra]
description = "Mechanism that establishes a connection between application UI and business data, enabling automatic synchronization so changes in one are reflected in the other."
category = "data"
related_terms = ["liveview", "phoenix", "assigns", "reactive-programming", "event-sourcing", "pubsub", "genserver"]
tags = ["glossary", "data-binding", "liveview", "phoenix", "reactive", "ui", "real-time"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Phoenix LiveView implements server-side data binding through socket assigns, enabling real-time UI updates without client-side JavaScript frameworks while maintaining the full power of Elixir pattern matching."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Data Binding", "LiveView", "assigns", "reactive", "glossary", "Prismatic Platform", "Phoenix"]
image = "/images/sections/glossary.png"
image_alt = "Data Binding - Prismatic Platform"
word_count = 900
see_also = ["capabilities", "architecture", "technologies"]
+++

## Definition

Data binding is the mechanism that creates a live connection between a data source and a consumer (typically a user interface), ensuring that changes to the underlying data are automatically propagated to the presentation layer and, in bidirectional binding, that user interactions update the data source. In traditional client-side frameworks, data binding operates through observer patterns, virtual DOM diffing, or reactive streams. In the Prismatic Platform's Phoenix LiveView architecture, data binding is implemented server-side through socket assigns, where state changes on the server trigger minimal DOM patches sent over WebSocket connections.

This server-side approach eliminates the need for client-side state management libraries, API serialization layers, and complex synchronization logic. The server holds the canonical state and pushes diffs to the browser, creating a fundamentally simpler architecture that retains real-time responsiveness.

## Technical Deep Dive

Phoenix LiveView's data binding model operates through three interconnected mechanisms: socket assigns for state management, HEEx templates for declarative rendering, and a diffing engine that computes minimal DOM patches.

| Binding Type | Mechanism | Direction | Example |
|-------------|-----------|-----------|---------|
| **Assign Binding** | `assign/3` on socket | Server -> Client | `assign(socket, :tools, tools)` |
| **Event Binding** | `phx-click`, `phx-change` | Client -> Server | `phx-click="filter"` |
| **Form Binding** | `phx-change` on forms | Bidirectional | `phx-change="validate"` |
| **PubSub Binding** | `Phoenix.PubSub` | External -> Server -> Client | `broadcast("osint:results", data)` |

When a socket assign changes, LiveView's diffing engine compares the new rendered output against the previous render, computes a minimal set of DOM operations, and sends only the changed portions over the WebSocket. This approach typically results in payloads of tens to hundreds of bytes even for complex page updates.

## Usage in Prismatic Platform

The Prismatic Platform uses LiveView data binding extensively across its OSINT toolbox, DD pipeline dashboard, and Academy learning interfaces. The OSINT toolbox at `/osint/toolbox` demonstrates sophisticated data binding patterns where tool execution results stream in real-time through PubSub into LiveView assigns.

```elixir
defmodule PrismaticWeb.OsintToolboxLive do
  use PrismaticWeb, :live_view

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:results")
    end

    {:ok, assign(socket,
      tools: PrismaticOsintCore.ToolRegistry.list_tools(),
      selected_tool: nil,
      results: [],
      loading: false
    )}
  end

  @impl Phoenix.LiveView
  def handle_event("select_tool", %{"slug" => slug}, socket) do
    tool = PrismaticOsintCore.ToolRegistry.get_tool(slug)
    {:noreply, assign(socket, selected_tool: tool, results: [])}
  end

  @impl Phoenix.LiveView
  def handle_event("execute", params, socket) do
    tool = socket.assigns.selected_tool
    Task.start(fn -> PrismaticOsintCore.execute(tool.slug, params) end)
    {:noreply, assign(socket, loading: true)}
  end

  @impl Phoenix.LiveView
  def handle_info({:osint_result, result}, socket) do
    {:noreply, assign(socket,
      results: [result | socket.assigns.results],
      loading: false
    )}
  end
end
```

## Code Examples

```elixir
defmodule PrismaticWeb.DashboardLive do
  @moduledoc """
  Real-time dashboard demonstrating multi-source data binding
  where multiple PubSub topics feed into a unified LiveView state.
  """

  use PrismaticWeb, :live_view

  @topics ["dd:pipeline", "osint:results", "alerts:security", "quality:metrics"]

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Enum.each(@topics, &Phoenix.PubSub.subscribe(Prismatic.PubSub, &1))
    end

    {:ok, assign(socket,
      dd_status: %{running: 0, completed: 0},
      osint_findings: [],
      security_alerts: [],
      quality_score: 100
    )}
  end

  @impl Phoenix.LiveView
  def handle_info({:dd_update, status}, socket) do
    {:noreply, assign(socket, dd_status: status)}
  end

  @impl Phoenix.LiveView
  def handle_info({:osint_finding, finding}, socket) do
    findings = [finding | Enum.take(socket.assigns.osint_findings, 49)]
    {:noreply, assign(socket, osint_findings: findings)}
  end

  @impl Phoenix.LiveView
  def handle_info({:security_alert, alert}, socket) do
    alerts = [alert | socket.assigns.security_alerts]
    {:noreply, assign(socket, security_alerts: alerts)}
  end
end
```

## Best Practices

1. **Minimize assign sizes** -- only store data the template actually renders; derive computed values in render callbacks rather than storing them in assigns.
2. **Use temporary assigns for large lists** -- `temporary_assigns: [results: []]` prevents memory accumulation for streaming data.
3. **Subscribe to PubSub only when connected** -- the `connected?(socket)` guard prevents duplicate subscriptions during static mount.
4. **Avoid unnecessary re-renders** -- assigning the same value to a key does not trigger a re-render in LiveView, but computing and assigning derived data on every event does.
5. **Use `assign_new/3` for data that should not change** -- prevents re-fetching on reconnection.

## Related Terms

- [ETS](@/glossary/ets.md) -- In-memory storage providing sub-millisecond data access for binding sources
- [Event Sourcing](@/glossary/event-sourcing.md) -- Pattern where data changes are captured as events driving binding updates
- [GenServer](@/glossary/genserver.md) -- OTP behaviour managing stateful data that binds to LiveView through PubSub
- [Immutability](@/glossary/immutability.md) -- Functional programming principle enabling reliable diff computation

## See Also

- [Technologies](@/technologies/_index.md) -- Phoenix LiveView and real-time web technologies
- [Architecture](@/architecture/_index.md) -- Platform architecture and data flow patterns
- [Capabilities](@/capabilities/_index.md) -- Real-time dashboard capabilities

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
