# Power Graph Integration

This module integrates real Power Graph data into the Prismatic Web application.

## Data Source

The primary source of truth is the JSON file located at:
`priv/power_graph/metadata/statistics.json` (Project Root)

## Data Structure

The `statistics.json` file is expected to follow this structure:

```json
{
  "entities": {
    "Person": { "count": 150 },
    "Company": { "count": 40 }
  },
  "relationships": {
    "WORKS_FOR": { "count": 120 }
  },
  "last_updated": "2026-02-17T01:47:39Z"
}
```

> **Note:** Current file structure is strictly empty objects, so the parsing logic handles both.

## Usage

To access the data in Elixir:

```elixir
PrismaticWeb.Contexts.PowerGraph.get_statistics()
```

## UI Integration

The data is visualized in:

- `PrismaticWeb.IdeLiveRevamped` (Inspector Pane > Relations)
- `PrismaticWeb.Live.GraphAnalysisLive` (if applicable)

## Updates

To update the data, an external process (KuzuDB extractor or Crawler) must write to the `statistics.json` file. The Web App reads this file on demand (or can be cached).

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../../../docs/ghl/README.md)
