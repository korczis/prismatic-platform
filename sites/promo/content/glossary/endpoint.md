+++
title = "Endpoint"
weight = 15
[extra]
category = "architecture"
description = "Phoenix entry point that handles all incoming HTTP connections, configuring plugs, sockets, and serving static assets."
related_terms = ["phoenix", "plug", "liveview"]
+++

## Definition

A Phoenix Endpoint is the entry point for all web requests in a Phoenix application. It is a Plug pipeline that sits between the web server (Cowboy/Bandit) and the application's router. The endpoint configures foundational concerns: static file serving, session management, request parsing, logging, and WebSocket/LiveView socket connections.

Each Phoenix application has exactly one endpoint, defined as a module using `Phoenix.Endpoint`.

## Context in Prismatic

The Prismatic Platform runs multiple Phoenix endpoints across its umbrella applications. `PrismaticWeb.Endpoint` (port 4000) serves the LiveView dashboard with real-time security monitoring. `PrismaticApi.Endpoint` (port 4004) handles the auto-introspecting REST API with OpenAPI spec generation. Each endpoint configures its own plug pipeline, socket connections, and static asset paths independently.

## Key Characteristics

- **Single Entry Point**: All HTTP traffic for an app flows through its endpoint
- **Plug Pipeline**: Chains foundational plugs before reaching the router
- **Socket Configuration**: Defines WebSocket and LiveView socket paths
- **Static Assets**: Serves CSS, JS, and image files directly

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Framework defining the Endpoint behavior
- [Plug](@/glossary/plug.md) - Composable middleware used in endpoint pipelines
- [LiveView](@/glossary/liveview.md) - Real-time UI connected through endpoint sockets

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture
