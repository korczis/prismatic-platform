+++
title = "Prismatic Perimeter Web"
weight = 44
[extra]
icon = "presentation-chart-bar"
color = "rose"
description = "LiveView dashboard for EASM - security ratings, asset inventory, and compliance views"
category = "Security"
files = "280"
status = "Production"
+++

## Overview

Prismatic Perimeter Web provides the LiveView-based dashboard for External Attack Surface Management. It presents security ratings, asset inventories, compliance assessments, and risk trends through real-time interactive visualizations. The dashboard updates automatically as new intelligence is collected.

## Key Features

### Dashboard Views
- Overview dashboard with key security metrics
- Asset inventory with filtering and sorting
- Compliance assessment detail views
- Security rating history and trends

### Real-Time Updates
- LiveView WebSocket connections for instant updates
- Real-time asset discovery notifications
- Live security rating changes
- Compliance status change alerts

### Visualization
- Security rating gauge with grade display
- Asset topology map
- Compliance framework coverage heatmap
- Risk trend charts with drill-down

## Routes

| Route | View |
|-------|------|
| `/perimeter` | Main dashboard overview |
| `/perimeter/assets` | Asset inventory |
| `/perimeter/compliance` | Compliance assessment |
| `/perimeter/easm` | Advanced EASM view |

## Technology

Built with Phoenix LiveView, TailwindCSS, and Flowbite components. All visualizations are server-rendered with minimal JavaScript. Real-time updates via WebSocket push.
