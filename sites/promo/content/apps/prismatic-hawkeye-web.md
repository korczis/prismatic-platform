+++
title = "Prismatic Hawkeye Web"
weight = 68
[extra]
icon = "eye"
color = "emerald"
description = "Visitor intelligence dashboard with real-time analytics and behavioral tracking"
category = "Intelligence"
files = "210"
status = "Production"
+++

## Overview

Prismatic Hawkeye Web provides the LiveView dashboard for the HAWKEYE visitor intelligence system. It displays real-time visitor analytics, behavioral patterns, threat indicators, and entity intelligence gathered from web traffic analysis.

## Key Features

### Real-Time Dashboard
- Live visitor count and geographic distribution
- Behavioral pattern visualization
- Threat indicator alerts
- Technology stack fingerprinting display

### Analytics Views
- Visitor segmentation by behavior patterns
- Geographic heatmap of access origins
- Temporal access pattern analysis
- Bot vs human traffic classification

### Intelligence Reports
- Entity-specific intelligence summaries
- Automated threat briefings
- Periodic analytics reports
- Custom dashboard configurations

## Routes

| Route | View |
|-------|------|
| `/hawkeye` | Main intelligence dashboard |
| `/hawkeye/visitors` | Visitor details and history |
| `/hawkeye/threats` | Active threat indicators |
| `/hawkeye/analytics` | Analytics and reporting |

## Usage

The web interface is served via Phoenix LiveView with real-time WebSocket updates. Access is controlled through the platform's authentication and RBAC system.
