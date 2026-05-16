# Why Use Phoenix LiveView for the UI?

Phoenix LiveView enables real-time bidirectional communication between Prismatic's backend reasoning engine and the investigator's browser without requiring a separate frontend build pipeline. Investigators see investigation progress, topology changes, and agent results in real-time without page refreshes.

**Key advantages**:

1. **Real-time updates**: When an agent completes analysis and updates the KuzuDB graph, Prismatic pushes the change to all investigators' browsers instantly. No "refresh to see updates" workflow.

2. **Stateful UI**: LiveView maintains session state on the server, not the client. Investigators can navigate pages, filter data, and adjust views — all state persists across sessions. No client-side state management complexity.

3. **WebSocket efficiency**: LiveView uses WebSocket for bidirectional communication, reducing latency vs. HTTP polling. Investigation network diagrams update in milliseconds when data changes.

4. **Server-side rendering**: Prismatic's complex visualizations (network topology graphs, relationship matrices, confidence distributions) are rendered server-side, then streamed to browser. No heavy JavaScript frontend required — reduces attack surface and simplifies deployment.

5. **Integrated with Elixir**: LiveView is native to Phoenix/Elixir. Investigators' UI logic and backend reasoning logic are in the same codebase, with direct access to the same data structures. No API translation layer needed.

6. **Form handling**: LiveView handles form submissions (e.g., "Add note to investigation") with server-side validation and automatic error handling. No POST/AJAX boilerplate required.

**Practical experience**: Investigators report that Prismatic's UI feels "responsive" and "alive" — changes appear immediately without waits or stutters. This responsiveness is a direct result of LiveView's architecture.

**Performance**: Prismatic's 97.8% route coverage (527/539 routes tested) includes LiveView integration tests validating that investigations with 100+ entities load and update in <500ms.

**Further reading**: [Architecture](/architecture/phoenix-liveview/) | [Performance](/architecture/)