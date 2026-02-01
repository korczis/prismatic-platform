+++
title = "Phoenix LiveView"
weight = 7
[extra]
description = "Server-rendered reactive UI framework for real-time dashboards"
category = "architecture"
related_terms = ["tailwindcss", "flowbite", "umbrella-application"]
+++

## Definition

Phoenix LiveView is a server-rendered reactive UI framework built on the Phoenix web framework and Elixir/OTP. It enables rich, real-time user interfaces without writing client-side JavaScript by maintaining a persistent WebSocket connection between the browser and server. DOM updates are computed server-side and sent as minimal diffs over the wire.

## Context

The Prismatic Platform uses Phoenix LiveView for all interactive dashboards, including the Perimeter EASM dashboard at `/perimeter`, asset inventory views, and compliance monitoring interfaces. LiveView's server-side rendering model integrates naturally with Elixir's process model, allowing each user session to be backed by a dedicated GenServer process with access to the full platform state via ETS and Ecto.

## See Also

- [TailwindCSS](/glossary/tailwindcss/) - Mandatory styling framework for LiveView templates
- [Flowbite](/glossary/flowbite/) - Component library used in LiveView UIs
- [Umbrella Application](/glossary/umbrella-application/) - Project structure housing the web app
- [Telemetry](/glossary/telemetry/) - Instrumentation for LiveView performance
