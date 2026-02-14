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

## Abstract

Prismatic Browser provides headless browser automation capabilities for web content collection that requires JavaScript rendering, managing a supervised pool of Chromium instances for parallel page loading, screenshot capture, DOM extraction, and interaction automation. The system is essential for [OSINT](@/glossary/osint.md) collection from modern JavaScript-heavy web applications where HTTP-only crawling returns empty or incomplete content. The architecture implements a pool manager that maintains configurable browser instances with automatic recycling, health monitoring, and memory-aware scaling. Anti-detection features include user-agent rotation, fingerprint management, proxy rotation with health checking, and request timing randomization to avoid triggering anti-bot protections on target sites.

## 1. Introduction

### 1.1 Problem Statement

Modern web applications render content dynamically through JavaScript execution. A standard HTTP client retrieving the HTML source of such applications receives only the application shell without rendered content. Government portals, financial services, and corporate websites increasingly use single-page application architectures that load data asynchronously after initial page load. OSINT collection from these sources requires a full browser environment that executes JavaScript, waits for content rendering, and then extracts the final DOM state.

Prismatic Browser provides this capability as a managed pool of headless browsers, abstracting the complexity of browser lifecycle management, resource control, and anti-detection measures.

### 1.2 Design Goals

1. **Managed browser pool** -- configurable pool of headless Chromium instances with automatic lifecycle management.
2. **JavaScript rendering** -- full browser execution environment for dynamic content rendering.
3. **Content extraction** -- CSS selector and XPath-based data extraction from rendered DOM.
4. **Screenshot capture** -- full-page and element-level screenshot capability at configurable resolutions.
5. **Anti-detection** -- user-agent rotation, fingerprint management, and proxy support to avoid bot detection.
6. **Resource control** -- memory limits, instance recycling, and request queuing to prevent resource exhaustion.

### 1.3 Scope

Prismatic Browser covers browser-based content collection. Standard HTTP crawling is handled by [Prismatic Crawler Core](/apps/prismatic-crawler-core/). Browser automation for form submission and multi-step interaction is supported but not the primary use case.

## 2. Architecture

### 2.1 System Design

```
Request Queue (priority-based)
       |
  Pool Manager
  (instance allocation, health monitoring)
       |
  +----+----+----+----+----+
  |    |    |    |    |    |
  Browser Browser Browser Browser Browser
  Instance Instance Instance Instance Instance
       |
  Page Load → JavaScript Execution → Wait for Selector
       |
  Content Extraction (CSS/XPath selectors)
  Screenshot Capture (full page/element)
  PDF Generation
       |
  Result Return → Instance Recycle
```

### 2.2 Core Components

| Module | Responsibility |
|--------|----------------|
| `PrismaticBrowser` | Public facade: `render/2`, `screenshot/2`, `extract/2` |
| `PrismaticBrowser.PoolManager` | Browser instance pool lifecycle management |
| `PrismaticBrowser.Instance` | Individual browser instance wrapper with health monitoring |
| `PrismaticBrowser.Extractor` | CSS selector and XPath-based DOM data extraction |
| `PrismaticBrowser.Screenshot` | Screenshot capture at configurable resolutions and formats |
| `PrismaticBrowser.AntiDetection` | User-agent rotation, fingerprint management, proxy support |
| `PrismaticBrowser.RequestQueue` | Priority-based request queuing with timeout management |

### 2.3 Process Topology

```
PrismaticBrowser.Application (Supervisor, :one_for_one)
+-- PrismaticBrowser.PoolManager (GenServer)
|     Manages browser instance pool, allocation, recycling
+-- PrismaticBrowser.RequestQueue (GenServer)
|     Priority queue for pending browser requests
+-- PrismaticBrowser.HealthMonitor (GenServer)
      Periodic instance health checks and memory monitoring
```

### 2.4 Data Flow

Requests enter the RequestQueue with priority ordering. The PoolManager allocates an available browser instance (or queues the request if all instances are busy). The instance navigates to the target URL, executes JavaScript, waits for the specified selector or timeout, and performs the requested operation (extraction, screenshot, or PDF generation). Results are returned to the caller, and the instance is recycled (cleared of cookies, cache, and state) for reuse.

## 3. Implementation

### 3.1 Key Algorithms

**Instance Recycling**. After each request, browser instances are recycled by clearing cookies, local storage, and navigation history. Instances are fully restarted after a configurable number of requests (default 100) to prevent memory leaks from accumulating JavaScript heap usage.

**Anti-Detection**. Each request uses a randomly selected user-agent string from a pool of current browser versions. Browser fingerprint attributes (canvas, WebGL, fonts) are randomized. Request timing includes configurable random delays to simulate human browsing patterns.

### 3.2 Data Structures

```elixir
defmodule PrismaticBrowser.RenderResult do
  @type t :: %__MODULE__{
    url: String.t(),
    status: pos_integer(),
    content: String.t(),
    extracted_data: map() | nil,
    screenshot: binary() | nil,
    render_time_ms: pos_integer(),
    javascript_errors: [String.t()]
  }
end
```

### 3.3 API Surface

```elixir
# Render and extract content
@spec render(String.t(), keyword()) :: {:ok, RenderResult.t()} | {:error, term()}
PrismaticBrowser.render("https://example.com",
  wait_for: "#main-content", extract: :text)

# Capture screenshot
@spec screenshot(String.t(), keyword()) :: {:ok, binary()} | {:error, term()}
PrismaticBrowser.screenshot("https://example.com",
  width: 1920, height: 1080, format: :png)

# Extract structured data
@spec extract(String.t(), map()) :: {:ok, map()} | {:error, term()}
PrismaticBrowser.extract("https://example.com", %{
  title: "h1", items: "ul.results li", links: "a[href]"})
```

### 3.4 Configuration

```elixir
config :prismatic_browser,
  pool_size: 5,
  max_requests_per_instance: 100,
  request_timeout: 30_000,
  page_load_timeout: 15_000,
  memory_limit_mb: 512,
  user_agent_pool_size: 50,
  proxy_rotation: true,
  anti_detection: true
```

## 4. Integration

### 4.1 Dependencies

| Application | Relationship |
|-------------|--------------|
| [Prismatic Cache](/apps/prismatic-cache/) | Rendered content caching |
| [Prismatic Resilience](/apps/prismatic-resilience/) | [Circuit breaker](@/glossary/circuit-breaker.md)s for failing sites |

### 4.2 Dependents

| Application | Relationship |
|-------------|--------------|
| [Prismatic Crawler](/apps/prismatic-crawler/) | JavaScript-rendered page collection |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | OSINT source content extraction |
| [Prismatic Perimeter](/apps/prismatic-perimeter/) | Target website analysis |

### 4.3 Inter-Process Communication

The PoolManager allocates instances via [GenServer](@/glossary/genserver.md) calls. Rendering operations are dispatched as supervised tasks for timeout management.

### 4.4 External Integrations

Chromium browser binary (headless mode). Chrome DevTools [Protocol](@/glossary/protocol.md) for browser control.

## 5. Performance

### 5.1 Benchmarks

| Operation | Latency | Notes |
|-----------|---------|-------|
| Page render (simple) | 1-3s | Including JavaScript execution |
| Page render (complex SPA) | 3-10s | Multiple async data loads |
| Screenshot capture | 500ms-2s | After page render |
| DOM extraction | < 100ms | After page render |
| Instance recycling | 200-500ms | Clear state + verify health |

### 5.2 Scalability

Pool size determines concurrent rendering capacity. Each instance consumes approximately 100-200MB of memory. Scaling requires additional memory allocation.

### 5.3 Resource Requirements

| Resource | Minimum | Recommended |
|----------|---------|-------------|
| Memory | 1 GB (2 instances) | 4 GB (10 instances) |
| CPU | 2 cores | 4 cores |

## 6. Testing Strategy

### 6.1 Unit Tests

Extractor tests verify CSS selector and XPath extraction against known HTML structures. Anti-detection tests verify user-agent rotation and fingerprint randomization.

### 6.2 Integration Tests

Full rendering pipeline tests load known web pages and verify content extraction, screenshot capture, and error handling.

### 6.3 Property-Based Testing

StreamData generators produce random CSS selectors and URLs to verify that the browser pool handles all inputs without crashing or leaking instances.

## 7. Security Considerations

### 7.1 Threat Model

Malicious web pages could attempt to exploit browser vulnerabilities. Sandboxed Chromium execution with restricted permissions mitigates this risk. No file system access or network access beyond the target page is permitted from the browser context.

### 7.2 Access Control

Browser automation requires `osint_query` permission. All rendered content is subject to the platform's data handling policies.

## 8. Operational Considerations

### 8.1 Deployment

Requires Chromium binary installed on the host system. The pool starts automatically on application boot.

### 8.2 Monitoring

[Telemetry](@/glossary/telemetry.md) events: `[:prismatic, :browser, :render]`, `[:prismatic, :browser, :instance_recycled]`, `[:prismatic, :browser, :pool_exhausted]`. Key [metrics](@/glossary/metrics.md) include render latency, pool utilization, and memory consumption.

### 8.3 Troubleshooting

| Symptom | Likely Cause | Resolution |
|---------|-------------|------------|
| Pool exhausted | Too many concurrent requests | Increase pool size or queue timeout |
| Memory growth | Instance not recycling | Check recycling configuration |
| Render timeout | Slow target site or heavy JavaScript | Increase page load timeout |
| Empty content | JavaScript rendering incomplete | Increase wait timeout or add selector wait |

## 9. Future Work

Planned enhancements include multi-browser support (Firefox, WebKit), distributed browser pool across cluster nodes, intelligent wait strategies based on page load patterns, and integration with [Prismatic HAWKEYE](/apps/prismatic-hawkeye/) for screenshot-based visual analysis.

## References

- [Prismatic Crawler](/apps/prismatic-crawler/) -- HTTP-based crawling infrastructure
- [Prismatic OSINT Core](/apps/prismatic-osint-core/) -- Intelligence source layer
- [Chrome DevTools Protocol](https://chromedevtools.github.io/devtools-protocol/) -- Browser automation protocol

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Designs adapter interfaces for browser pool management, anti-detection strategies, and content extraction methods
- [Alert Management Specialist](@/agents/alert-management-specialist.md) -- Configures alerting for pool exhaustion, instance health degradation, and memory limit violations
- [Competitor Researcher](@/agents/competitor-researcher.md) -- Leverages browser automation capabilities for competitive intelligence collection from JavaScript-heavy web applications

## Related Capabilities

- [Intelligence Synthesis](@/capabilities/intelligence-synthesis.md) -- Combines browser-rendered content with other OSINT sources for comprehensive intelligence extraction
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Monitors browser pool utilization, render latency, and instance health in real time for operational awareness
- [Quality Gates](@/capabilities/quality-gates.md) -- Validates content extraction accuracy and pool management reliability through integration testing
