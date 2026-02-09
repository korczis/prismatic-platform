+++
title = "Phoenix"
weight = 23
[extra]
category = "framework"
description = "Elixir web framework built on OTP providing real-time capabilities through channels and LiveView, with fault-tolerant request handling via BEAM processes."
related_terms = ["otp", "beam", "liveview", "flowbite", "endpoint", "graphql", "channel", "elixir", "plug", "pubsub"]
+++

## Definition

Phoenix is a productive, fault-tolerant web framework written in Elixir that leverages [OTP](@/glossary/otp.md) and the [BEAM](@/glossary/beam.md) virtual machine for building scalable, real-time web applications. Created by Chris McCord, Phoenix combines the developer productivity of frameworks like Ruby on Rails with the performance and reliability characteristics of Erlang/OTP systems.

Phoenix's architecture processes each HTTP request in an isolated BEAM process, meaning a slow or crashing request cannot affect other connections. Its channel system provides real-time bidirectional communication through WebSockets, and [LiveView](@/glossary/liveview.md) enables rich, interactive UIs rendered entirely on the server without custom JavaScript.

## Context in Prismatic

Phoenix powers the Prismatic Platform's web interfaces through the `prismatic_web` application (port 4000) and the `prismatic_api` application (port 4004). The web layer uses Phoenix LiveView with [Flowbite](@/glossary/flowbite.md) components and TailwindCSS for all dashboards, including the Perimeter EASM dashboard, agent monitoring views, and the quality floor guardian interface.

The `prismatic_api` application leverages Phoenix's Plug pipeline and OpenApiSpex for automatic REST API generation, where every `Prismatic*` facade function is auto-discovered and exposed as a documented endpoint.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **Router** | Macro-based routing with pipeline middleware (Plugs) |
| **Controllers** | Request handlers spawned as isolated BEAM processes |
| **LiveView** | Server-rendered real-time UI with minimal JavaScript |
| **Channels** | WebSocket-based bidirectional communication |
| **PubSub** | Distributed publish-subscribe for real-time events |
| **Endpoint** | HTTP server configuration and supervision |
| **Telemetry** | Built-in instrumentation for request metrics |

## Related Terms

- [OTP](@/glossary/otp.md) - Foundation runtime Phoenix is built upon
- [BEAM](@/glossary/beam.md) - Virtual machine executing Phoenix processes
- [LiveView](@/glossary/liveview.md) - Phoenix's real-time UI framework
- [Flowbite](@/glossary/flowbite.md) - UI component library used with Phoenix

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
- [Architecture](@/architecture/_index.md) - Platform architecture
