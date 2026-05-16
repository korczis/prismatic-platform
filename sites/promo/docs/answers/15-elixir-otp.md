# Why Build on Elixir/OTP?

Elixir/OTP is chosen for Prismatic because it combines fault tolerance, concurrency, and hot code reloading in ways that match the operational requirements of autonomous AI investigations: 552 agents must coordinate reliably, failures in one agent must not crash the platform, and system updates must not interrupt ongoing investigations.

**Key properties**:

1. **Lightweight concurrency**: OTP processes are extremely cheap (~1-2 KB memory each); Prismatic runs thousands of processes simultaneously coordinating agent tasks without thread-pool bottlenecks.

2. **Supervision trees**: Every agent process is supervised. If an agent crashes (e.g., a source API times out), the supervisor restarts it with exponential backoff. This is why Prismatic investigations complete despite intermittent failures.

3. **Message passing**: Agents communicate via immutable messages, not shared state. This eliminates race conditions and makes reasoning about concurrent logic straightforward.

4. **Hot reloading**: Code updates deploy without restarting the platform or interrupting live investigations. Critical for an evolving intelligence system that must fix agent bugs without losing work.

5. **Pattern matching**: Elixir's pattern matching makes it natural to express domain logic (e.g., "if company owns >50% and votes shares, then control is explicit") directly in code.

6. **Umbrella architecture**: Prismatic is 93 specialized applications (agents, adapters, API layers, UI) coordinated in a single codebase. Elixir umbrella projects make this modular organization native to the language.

**Contrast**: Python/Node.js lack native concurrency (Python has GIL; Node.js has event loop bottlenecks). Java is concurrent but verbose. Go is concurrent but lacks the supervision tree discipline. Rust is concurrent but requires manual ownership reasoning. Elixir/OTP gets concurrency right for exactly Prismatic's use case: thousands of independent agents, each with failure recovery, coordinating under uncertainty.

**Production maturity**: OTP has powered Ericsson's telecom infrastructure for 30+ years. Prismatic's 5-year uptime target relies on this foundation.

**Further reading**: [Architecture](/architecture/) | [Development Standards](.claude/modules/domains/development/)