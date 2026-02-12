+++
title = "Phoenix LiveView"
weight = 7
[extra]
description = "Server-rendered reactive UI framework for real-time dashboards"
category = "architecture"
related_terms = ["tailwindcss", "flowbite", "umbrella-application", "elixir", "telemetry", "genserver"]
+++

## Definition

Phoenix LiveView is a server-rendered reactive UI framework built on the Phoenix web framework and Elixir/OTP. It enables rich, real-time user interfaces without writing client-side JavaScript by maintaining a persistent WebSocket connection between the browser and server. DOM updates are computed server-side and sent as minimal diffs over the wire, providing instant interactivity with server-side state management.

## Context in Prismatic

The Prismatic Platform uses Phoenix LiveView for all interactive dashboards, including the Perimeter EASM dashboard at `/perimeter`, asset inventory views, and compliance monitoring interfaces. LiveView's server-side rendering model integrates naturally with Elixir's process model, allowing each user session to be backed by a dedicated GenServer process with access to the full platform state via ETS and Ecto. All LiveView templates use TailwindCSS with Flowbite components exclusively.

## Key Characteristics

- **Server-Side Rendering**: All UI logic runs on the server, eliminating client-side JavaScript complexity
- **WebSocket Diffs**: Only changed DOM elements are transmitted, providing sub-millisecond UI updates
- **Process-Backed Sessions**: Each user session runs in its own GenServer with full OTP fault tolerance
- **TailwindCSS Integration**: Mandatory use of TailwindCSS utilities and Flowbite components for styling

## Related Terms

- [TailwindCSS](@/glossary/tailwindcss.md) - Mandatory styling framework for LiveView templates
- [Flowbite](@/glossary/flowbite.md) - Component library used in LiveView UIs
- [Umbrella Application](@/glossary/umbrella-application.md) - Project structure housing the web application
- [Telemetry](@/glossary/telemetry.md) - Instrumentation for LiveView performance monitoring
- [Elixir](@/glossary/elixir.md) - The language powering server-side LiveView logic

## See Also

- [Technologies](@/technologies/_index.md) - Technology stack details
- [Architecture](@/architecture/_index.md) - Platform architecture overview
