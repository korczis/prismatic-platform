+++
title = "Real-time"
weight = 50

[extra]
description = "System behavior where data processing and delivery occur with minimal latency, typically sub-second, enabling live updates, streaming dashboards, and immediate user feedback."
category = "architecture"
related_terms = ["websocket", "server-sent-events", "liveview", "pubsub", "time-to-first-byte", "throughput"]
tags = ["real-time", "liveview", "websocket", "streaming", "pubsub", "latency", "phoenix"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "6 min"
difficulty = "intermediate"
quality_score = 86
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Prismatic Platform achieves real-time behavior through Phoenix LiveView, PubSub event broadcasting, and BEAM's soft real-time scheduling guarantees."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Real-time", "LiveView", "PubSub", "streaming", "glossary", "Prismatic Platform", "BEAM"]
image = "/images/sections/glossary.png"
image_alt = "Real-time - Prismatic Platform"
word_count = 950
see_also = ["capabilities", "architecture"]
+++

## Definition

**Real-time** describes systems that process and deliver data with latency low enough that users perceive updates as instantaneous. In computing, "real-time" spans a spectrum: hard real-time systems (embedded, safety-critical) guarantee response within a fixed deadline, while soft real-time systems (web applications, dashboards) aim for sub-second latency with statistical guarantees rather than absolute ones.

The BEAM virtual machine provides soft real-time guarantees through preemptive scheduling -- no single process can monopolize a scheduler for more than a reduction budget (approximately 4,000 function calls), ensuring all processes get fair CPU time. This makes Elixir and Phoenix naturally suited for real-time web applications, as hundreds of thousands of concurrent WebSocket connections can coexist without any single connection starving others.

## Technical Deep Dive

Real-time web architectures typically use one of three transport mechanisms: WebSockets (full-duplex persistent connections), Server-Sent Events (server-to-client streaming over HTTP), or long-polling (legacy fallback). Phoenix LiveView abstracts these transports behind a channel-based model, using WebSocket by default with automatic fallback to long-polling.

The real-time data flow in Phoenix follows a PubSub pattern. When state changes occur (a new OSINT tool execution completes, a DD pipeline stage finishes, an alert triggers), the responsible process broadcasts a message to a PubSub topic. All LiveView processes subscribed to that topic receive the message and push DOM patches to their connected clients. The patches are minimal diffs -- only changed elements are transmitted, not the full page.

BEAM's scheduler architecture ensures real-time behavior at the VM level. Each scheduler thread runs on a dedicated CPU core, and the reduction-based preemption guarantees that no process can block the scheduler. The garbage collector is per-process (not stop-the-world), so GC pauses in one process do not affect others.

## Usage in Prismatic Platform

Real-time behavior is central to several platform features. The OSINT toolbox provides streaming progress updates during tool execution via PubSub topic `"osint:tool_execution"`. The DD pipeline dashboard at `/hub/dd/pipeline` receives real-time updates through the `"dd:pipeline"` PubSub topic. The Perimeter EASM dashboard shows live security rating changes as asset discovery progresses.

The platform enforces real-time performance standards: page loads under 250ms, server-side render under 100ms, LiveView mount under 150ms, and `handle_event` under 50ms. These are blocking quality gates -- violations prevent merge.

## Code Examples

```elixir
defmodule PrismaticWeb.OsintToolLive do
  @moduledoc """
  Real-time OSINT tool execution with streaming progress.
  Demonstrates PubSub subscription and LiveView push updates.
  """

  use PrismaticWeb, :live_view

  alias PrismaticOsintCore.ToolRegistry

  @impl true
  def mount(%{"tool" => slug}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "osint:execution:#{slug}")
    end

    tool = ToolRegistry.get_by_slug(slug)

    {:ok, assign(socket, tool: tool, status: :idle, progress: 0, results: nil)}
  end

  @impl true
  def handle_info({:execution_progress, progress}, socket) do
    {:noreply, assign(socket, progress: progress, status: :running)}
  end

  @impl true
  def handle_info({:execution_complete, results}, socket) do
    {:noreply, assign(socket, results: results, status: :complete, progress: 100)}
  end

  @impl true
  def handle_event("execute", params, socket) do
    tool = socket.assigns.tool
    topic = "osint:execution:#{tool.slug}"

    Task.Supervisor.start_child(PrismaticOsintCore.TaskSupervisor, fn ->
      {:ok, results} = ToolRegistry.execute(tool.slug, params)
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, topic, {:execution_complete, results})
    end)

    {:noreply, assign(socket, status: :running, progress: 0)}
  end
end
```

## Best Practices

1. **Subscribe only when connected** -- guard PubSub subscriptions with `connected?(socket)` to avoid subscribing during static render.
2. **Throttle high-frequency updates** -- for progress bars and metrics, debounce broadcasts to 100ms intervals to avoid overwhelming clients.
3. **Use targeted topics** -- broadcast to specific topics (e.g., `"dd:pipeline:#{run_id}"`) rather than global topics to minimize unnecessary message delivery.
4. **Keep handle_info fast** -- real-time handlers should assign data and return immediately; never perform blocking operations in handle_info callbacks.
5. **Test with concurrent connections** -- real-time behavior under load differs from single-user testing; use tools like `k6` or custom load generators.

## Related Terms

- [WebSocket](@/glossary/websocket.md) -- the transport protocol enabling persistent real-time connections
- [Server-Sent Events](@/glossary/server-sent-events.md) -- unidirectional real-time streaming
- **Time to First Byte** -- latency metric for initial response delivery
- **Throttling** -- rate control for real-time event streams
- **Session** -- the connection context for real-time communication

## See Also

- [Phoenix LiveView Documentation](https://hexdocs.pm/phoenix_live_view/)
- [Platform Architecture](/architecture/)
- [Performance Standards](/capabilities/)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
