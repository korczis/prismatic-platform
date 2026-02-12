+++
title = "Prismatic Web"
weight = 47
[extra]
category = "technology"
description = "Phoenix LiveView web interface serving platform dashboards on port 4000"
related_terms = ["phoenix", "liveview", "tailwindcss", "flowbite", "easm", "hawkeye"]
+++

## Definition

Prismatic Web (`prismatic_web`) is the Phoenix-based web application that serves the Prismatic Platform's interactive dashboards and user interfaces. Running on port 4000, it uses Phoenix LiveView for real-time, server-rendered interfaces with TailwindCSS and Flowbite for styling. The application provides routes for the Perimeter EASM dashboard (`/perimeter`), asset inventory, compliance assessment, and visitor intelligence. It integrates RBAC authentication, CSRF protection, and Content Security Policy headers for security.

## Context in Prismatic

Within the Prismatic Platform's 89-app umbrella, prismatic_web serves as the primary user-facing application. It renders LiveView dashboards that connect to backend applications like prismatic_perimeter for EASM data, prismatic_agents for agent status, and prismatic_storage adapters for data retrieval. The web layer enforces the TailwindCSS-first mandate with zero inline styles or custom CSS. Routes include `/perimeter` (EASM dashboard), `/perimeter/assets` (asset inventory), `/perimeter/compliance` (compliance assessment), and `/perimeter/easm` (advanced EASM views).

## Key Characteristics

- **LiveView Real-Time**: Server-rendered interactive UI with WebSocket-driven updates, no client-side framework
- **TailwindCSS + Flowbite**: Utility-first styling with component library for consistent design
- **RBAC Protected**: Role-based access control on every route and LiveView component
- **Multi-Dashboard**: Serves EASM, compliance, asset inventory, and intelligence dashboards from a single application

## Related Terms

- [Phoenix](@/glossary/phoenix.md) - Web framework powering prismatic_web's HTTP and WebSocket handling
- [LiveView](@/glossary/liveview.md) - Server-rendered interactive UI technology used throughout
- [TailwindCSS](@/glossary/tailwindcss.md) - Utility-first CSS framework mandated for all styling
- [Flowbite](@/glossary/flowbite.md) - Component library providing UI building blocks
- [EASM](@/glossary/easm.md) - External attack surface management dashboards served by prismatic_web

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
