+++
title = "Chart"
weight = 50
[extra]
description = "A graphical representation of data that transforms raw numbers into visual patterns, enabling rapid comprehension of trends, distributions, and relationships"
category = "data-visualization"
related_terms = ["analytics", "correlation", "cross-tabulation", "anomaly-detection", "benchmark"]
complexity_level = "beginner"
platform_integration = "supporting"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["chart", "data visualization", "Chart.js", "graph", "dashboard", "analytics", "glossary", "Prismatic Platform"]
tags = ["glossary", "data-visualization", "dashboard"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Chart - Prismatic Platform"
+++

## Definition & Overview

A chart is a graphical representation of data that encodes quantitative or categorical information into visual elements such as position, length, area, color, and shape. Charts transform raw data into visual patterns that the human visual cortex can process orders of magnitude faster than tabular data -- a well-designed chart can communicate in seconds what would take minutes to extract from a spreadsheet.

The field of data visualization distinguishes between several chart families: comparison charts (bar, column), composition charts (pie, stacked area), distribution charts (histogram, box plot), relationship charts (scatter, bubble), and temporal charts (line, area). The choice of chart type is not aesthetic but analytical -- each type reveals different structural properties of the underlying data.

In the Prismatic Platform, charts serve as the primary interface between the platform's intelligence engines and human operators. The OSINT toolbox dashboards, Perimeter security ratings, DD pipeline status, and Academy progress tracking all rely on interactive Chart.js visualizations rendered within Phoenix LiveView pages. The promo site features 25 premium Chart.js interactive teasers across 626 application pages, demonstrating platform capabilities to prospective users.

## Technical Deep Dive

### Chart Type Selection Matrix

| Data Question | Best Chart Type | Prismatic Usage |
|---------------|----------------|-----------------|
| How do values compare? | Bar / Column | OSINT tool execution counts |
| What is the trend over time? | Line / Area | Security rating history |
| What is the distribution? | Histogram / Box plot | Confidence score distribution |
| What is the composition? | Pie / Donut / Stacked bar | Asset type breakdown |
| What is the relationship? | Scatter / Bubble | Threat correlation |
| What is the hierarchy? | Treemap / Sunburst | Agent tier structure |
| What is the flow? | Sankey / Alluvial | DD pipeline throughput |
| What is the geographic pattern? | Choropleth / Heatmap | OSINT source coverage |

### Chart.js Integration Pattern

```elixir
defmodule PrismaticWeb.Components.ChartComponent do
  @moduledoc """
  LiveView component for rendering Chart.js visualizations.
  Pushes data via hooks; Chart.js renders client-side.
  """

  use Phoenix.LiveComponent

  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div
      id={"chart-#{@id}"}
      phx-hook="ChartJS"
      data-chart-type={@type}
      data-chart-config={Jason.encode!(@config)}
      class="w-full h-64"
    >
      <canvas></canvas>
    </div>
    """
  end

  @spec update(map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def update(assigns, socket) do
    config = build_chart_config(assigns.type, assigns.data, assigns.options)
    {:ok, assign(socket, Map.put(assigns, :config, config))}
  end

  defp build_chart_config(:line, data, options) do
    %{
      type: "line",
      data: %{
        labels: data.labels,
        datasets: Enum.map(data.datasets, fn ds ->
          %{
            label: ds.label,
            data: ds.values,
            borderColor: ds[:color] || "#6366f1",
            tension: 0.3,
            fill: Map.get(options, :fill, false)
          }
        end)
      },
      options: %{
        responsive: true,
        maintainAspectRatio: false,
        plugins: %{legend: %{position: "top"}}
      }
    }
  end

  defp build_chart_config(:bar, data, _options) do
    %{
      type: "bar",
      data: %{
        labels: data.labels,
        datasets: Enum.map(data.datasets, fn ds ->
          %{label: ds.label, data: ds.values, backgroundColor: ds[:color] || "#6366f1"}
        end)
      },
      options: %{responsive: true, maintainAspectRatio: false}
    }
  end
end
```

### Performance Considerations

| Concern | Solution | Implementation |
|---------|----------|----------------|
| Large datasets (10K+ points) | Data decimation | Chart.js decimation plugin |
| Real-time updates | Incremental push | LiveView `push_event/3` |
| Multiple charts per page | Lazy loading | IntersectionObserver hook |
| Mobile responsiveness | Aspect ratio control | `maintainAspectRatio: false` |
| Accessibility | ARIA labels + data tables | Fallback `<table>` element |

## Architecture & Implementation

The Prismatic Platform implements a layered chart architecture. At the bottom layer, raw telemetry data flows through the platform's Telemetry pipeline into time-series aggregations. The middle layer transforms these aggregations into chart-ready data structures using dedicated formatter modules. The top layer renders charts via Chart.js hooks attached to Phoenix LiveView components.

This separation ensures that chart rendering never blocks the LiveView process. Data preparation happens in the LiveView `handle_info/2` callbacks (triggered by PubSub events), while Chart.js rendering happens entirely client-side via JavaScript hooks. Updates are pushed incrementally -- only changed data points are sent over the WebSocket, not the entire dataset.

For the promo site, charts are rendered statically using pre-computed data embedded in templates. The 25 premium Chart.js teasers use Alpine.js for interactivity (hover effects, tab switching) without requiring a LiveView connection, keeping the static site deployment simple while showcasing platform visualization capabilities.

## Usage in Prismatic Platform

The Perimeter security dashboard uses radar charts to visualize multi-dimensional security ratings across categories (network security, application security, DNS health, email security, patching cadence). The A-F grade translates to a numeric score (300-900) displayed as a gauge chart, with historical trend lines showing rating progression over time.

The OSINT toolbox dashboard renders execution statistics as bar charts (tools by category), line charts (execution frequency over time), and donut charts (success/failure ratios). Real-time execution progress uses animated progress indicators fed by PubSub streaming events.

The DD pipeline LiveView at `/hub/dd/pipeline` displays entity loading throughput as area charts, with separate series for each registered source (ForbesCz, Parliament, Senate, LocalGov). Anomaly detection highlights unusual loading patterns with contrasting colors, alerting operators to potential data quality issues.

## Cross-References

- [Analytics](@/glossary/analytics.md) - data analysis that charts visualize
- **Correlation** - statistical relationships shown via scatter charts
- **Cross-Tabulation** - pivot data often rendered as heatmap charts
- [Anomaly Detection](@/glossary/anomaly-detection.md) - outliers highlighted in chart visualizations
- **Livebooks**: `livebooks/domains/data_analysis/` - interactive chart creation
- **Academy**: Data visualization techniques in analytical topics

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
