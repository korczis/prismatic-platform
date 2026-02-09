+++
title = "LiveView"
weight = 16
[extra]
category = "framework"
description = "Phoenix real-time UI framework enabling server-rendered interactive interfaces over WebSockets without custom JavaScript."
related_terms = ["otp", "genserver", "flowbite", "easm", "channel", "endpoint", "phoenix", "pubsub"]
+++

## Definition

LiveView is a Phoenix framework feature that enables rich, real-time user interfaces rendered on the server and delivered over WebSocket connections. Unlike traditional SPAs (Single Page Applications), LiveView maintains UI state on the server, sending minimal DOM diffs to the client for efficient updates. This eliminates the need for separate JavaScript frontend frameworks while providing a responsive, interactive experience.

LiveView handles user events (clicks, form submissions, keyboard input) by sending them over the WebSocket to the server, which processes the event, updates the state, and sends back only the changed portions of the HTML.

## Context in Prismatic

LiveView powers all of Prismatic's real-time dashboards, including:
- The Prismatic Perimeter EASM dashboard at `/perimeter`
- The main web interface at port 4000
- Agent monitoring views
- Quality metric dashboards
- Color Team operation panels

The platform enforces TailwindCSS-first styling with Flowbite components for all LiveView templates, explicitly forbidding inline styles and custom CSS.

## Key Features

| Feature | Description |
|---------|-------------|
| **Server-Rendered** | HTML generated on the server, no client-side framework needed |
| **WebSocket Transport** | Bidirectional real-time communication |
| **DOM Diffing** | Only changed elements transmitted to client |
| **PubSub Integration** | Real-time updates from any process via Phoenix.PubSub |
| **Form Handling** | Built-in validation, changesets, and real-time form feedback |
| **Navigation** | `live_navigate` and `live_patch` for SPA-like navigation |
| **Upload** | Built-in file upload with progress tracking |
| **Presence** | User tracking across distributed nodes |

## Architecture

```
Browser <-- WebSocket --> Phoenix.Endpoint --> LiveView Process (GenServer)
                                                      |
                                                      v
                                              render/1 (HEEx template)
                                                      |
                                                      v
                                              DOM diff --> Browser patch
```

Each LiveView connection spawns a dedicated server-side process (GenServer) that:
1. Manages the view's state (assigns)
2. Handles user events
3. Subscribes to PubSub topics for real-time updates
4. Re-renders and sends DOM diffs on state changes

## Dashboard Routes

| Route | Description |
|-------|-------------|
| `/` | Main platform dashboard |
| `/perimeter` | EASM overview metrics |
| `/perimeter/assets` | Asset inventory |
| `/perimeter/compliance` | Compliance assessment |
| `/perimeter/easm` | Advanced EASM dashboard |

## Related Terms

- [OTP](@/glossary/otp.md) - Foundation providing process model for LiveView
- [GenServer](@/glossary/genserver.md) - Behavior underlying each LiveView process
- [Flowbite](@/glossary/flowbite.md) - Component library used with LiveView
- [EASM](@/glossary/easm.md) - Module with LiveView dashboards

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
- [Architecture](@/architecture/_index.md) - Platform architecture
