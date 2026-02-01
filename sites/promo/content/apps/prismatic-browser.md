+++
title = "Prismatic Browser"
weight = 28
[extra]
icon = "globe-alt"
color = "sky"
description = "Headless browser automation for web scraping, screenshots, and JavaScript rendering"
category = "Collection"
files = "170"
status = "Production"
+++

## Overview

Prismatic Browser provides headless browser automation capabilities for web content collection that requires JavaScript rendering. It manages a pool of browser instances for parallel page loading, screenshot capture, DOM extraction, and interaction automation. Essential for OSINT collection from modern JavaScript-heavy web applications.

## Key Features

### Browser Pool Management
- Configurable pool of headless Chrome/Chromium instances
- Automatic instance recycling and health monitoring
- Memory-aware scaling and resource limits
- Request queuing with priority support

### Content Collection
- Full JavaScript rendering before content extraction
- Screenshot capture at configurable resolutions
- PDF generation from web pages
- DOM snapshot with computed styles

### Anti-Detection
- User-agent rotation and fingerprint management
- Proxy rotation with health checking
- Request timing randomization
- Cookie and session management

## Architecture

```
Request Queue → Pool Manager → Browser Instance → Page Load → Content Extract
                    ↓                                  ↓
              Health Check          JavaScript Render + Screenshot
              Instance Recycle     DOM Extraction + PDF Generation
```

## Usage

```elixir
# Render and extract content
{:ok, content} = PrismaticBrowser.render("https://example.com",
  wait_for: "#main-content",
  extract: :text)

# Capture screenshot
{:ok, screenshot} = PrismaticBrowser.screenshot("https://example.com",
  width: 1920, height: 1080, format: :png)

# Extract structured data
{:ok, data} = PrismaticBrowser.extract("https://example.com", %{
  title: "h1",
  items: "ul.results li",
  links: "a[href]"
})
```
