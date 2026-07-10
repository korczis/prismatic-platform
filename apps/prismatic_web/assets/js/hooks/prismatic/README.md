# Prismatic Visual Runtime — JS hooks

Placeholder hook modules for the Prismatic dynamic widget runtime. None
of these hooks own business state — they consume LiveView-provided
`data-payload` (JSON) and `data-kind` attributes from the DOM and emit
interactions back through `pushEvent`.

## Files

| Module              | Purpose                                  | Wire-up status |
| ------------------- | ---------------------------------------- | -------------- |
| `widget_bus.js`     | Shared payload parsing + pushEvent helper | Standalone     |
| `chart_hook.js`     | Chart.js renderer (currently placeholder) | Not yet wired  |
| `cytoscape_hook.js` | Cytoscape.js topology (placeholder)       | Not yet wired  |
| `p5_hook.js`        | p5.js sketch host (placeholder)           | Not yet wired  |
| `three_hook.js`     | Three.js scene host (placeholder)         | Not yet wired  |

## Wiring into Phoenix LiveView

Edit `apps/prismatic_web/assets/js/app.js` and add:

```js
import { ChartHook } from "./hooks/prismatic/chart_hook";
import { CytoscapeHook } from "./hooks/prismatic/cytoscape_hook";
import { P5Hook } from "./hooks/prismatic/p5_hook";
import { ThreeHook } from "./hooks/prismatic/three_hook";

const Hooks = {
  // ... existing hooks ...
  PrismaticChart: ChartHook,
  PrismaticCytoscape: CytoscapeHook,
  PrismaticP5: P5Hook,
  PrismaticThree: ThreeHook,
};
```

Then update `VisualFrame.empty_visualization_frame/1` (or the future
`PrismaticGraphTopologyPanel` widget) to set `phx-hook="PrismaticChart"`
etc., matching the registered names.

## Contract

Each hook reads:

- `el.dataset.payload` — JSON-encoded `{ data, options }` map from the
  Prismatic `VisualContract`.
- `el.dataset.kind` — `chart`, `graph`, `cytoscape`, `p5`, or `three`.
- `el.dataset.widgetId` — the originating widget id, used for echo
  events.

Each hook emits via `pushEvent(eventType, payload)`:

- `node_select` (Cytoscape) — `{ "widget-id": id, payload: { id } }`
- `metric_select` (Chart) — when a chart point is clicked
- `simulation_run` (p5/three) — when a sketch / scene runs to completion

No hook should ever fabricate data. If the payload is empty or
malformed, the hook renders an explicit placeholder string so the
operator sees the contract failure rather than a fake visualization.
