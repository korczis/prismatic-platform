+++
title = "Restart Intensity"
weight = 50

[extra]
description = "An OTP supervisor configuration parameter that defines the maximum number of child process restarts allowed within a time period before the supervisor itself terminates."
category = "platform"
related_terms = ["supervision-strategy", "supervisor", "runtime", "scheduler", "reductions"]
tags = ["restart-intensity", "otp", "supervisor", "fault-tolerance", "elixir", "erlang", "beam"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "advanced"
quality_score = 85
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "Restart intensity prevents crash loops from consuming resources indefinitely, with Prismatic Platform tuning intensity per supervisor based on child criticality and expected failure rates."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["Restart Intensity", "OTP", "supervisor", "fault tolerance", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "Restart Intensity - Prismatic Platform"
word_count = 880
see_also = ["architecture", "capabilities"]
+++

## Definition

**Restart intensity** is an OTP supervisor configuration parameter expressed as `max_restarts` within `max_seconds`. If the number of child process restarts exceeds `max_restarts` within the `max_seconds` window, the supervisor considers the situation unrecoverable and terminates itself. This termination propagates up the supervision tree, allowing higher-level supervisors to take corrective action or, ultimately, allowing the application to restart entirely.

The restart intensity mechanism prevents infinite crash loops. Without it, a child process with a persistent bug would crash, be restarted, crash again, and repeat indefinitely -- consuming CPU, filling logs, and providing no useful service. By capping the restart rate, OTP ensures that truly broken processes escalate to higher authority rather than spinning in futile restart cycles.

## Technical Deep Dive

The default restart intensity in Elixir supervisors is 3 restarts in 5 seconds. This means a child can crash and restart up to 3 times in any 5-second sliding window. On the 4th crash within that window, the supervisor itself terminates.

Choosing the right restart intensity requires understanding the child's expected failure modes. Transient network errors might cause several rapid restarts but resolve quickly -- a higher intensity (e.g., 10 in 30 seconds) accommodates this. A child that crashes due to a code bug will fail on every restart regardless of intensity -- a lower intensity causes faster escalation to human intervention.

The sliding window implementation tracks restart timestamps. When a new restart occurs, timestamps older than `max_seconds` are discarded, and the remaining count is compared against `max_restarts`. This ensures the intensity limit applies to recent behavior, not historical cumulative restarts.

Restart intensity interacts with restart strategies (`:one_for_one`, `:one_for_all`, `:rest_for_one`). In `:one_for_all` mode, restarting one child restarts all children, which counts as multiple restarts against the intensity limit even though only one child originally failed.

## Usage in Prismatic Platform

Prismatic Platform's PrismaticSupervisor configures restart intensity per domain supervisor based on the criticality and expected reliability of children. The ToolRegistry supervisor uses a conservative intensity (3/5s) because registry failures indicate serious issues that should escalate quickly. The OSINT TaskSupervisor uses a liberal intensity (20/60s) because individual tool executions may fail due to external API errors, which is expected and transient.

## Code Examples

```elixir
defmodule PrismaticSupervisor.DomainSupervisor do
  @moduledoc """
  Domain-specific supervisor with tuned restart intensity.
  Different domains have different fault tolerance requirements.
  """

  use Supervisor

  @type domain :: :registry | :execution | :storage | :monitoring

  @intensities %{
    registry: {3, 5},
    execution: {20, 60},
    storage: {5, 10},
    monitoring: {10, 30}
  }

  @spec start_link({domain(), list()}) :: Supervisor.on_start()
  def start_link({domain, children}) do
    Supervisor.start_link(__MODULE__, {domain, children}, name: via(domain))
  end

  @impl true
  def init({domain, children}) do
    {max_restarts, max_seconds} = Map.fetch!(@intensities, domain)

    Supervisor.init(children,
      strategy: :one_for_one,
      max_restarts: max_restarts,
      max_seconds: max_seconds
    )
  end

  defp via(domain), do: {:via, Registry, {PrismaticSupervisor.Registry, {:domain, domain}}}
end
```

## Best Practices

1. **Tune per supervisor, not globally** -- different subsystems have different expected failure rates and criticality levels.
2. **Lower intensity for critical infrastructure** -- registries and storage supervisors should escalate quickly on repeated failures.
3. **Higher intensity for external I/O** -- HTTP clients, API adapters, and network operations experience transient failures that resolve without escalation.
4. **Monitor supervisor terminations** -- a supervisor hitting its restart intensity limit is a significant event that should trigger alerts.
5. **Test restart intensity in staging** -- simulate failure scenarios to verify that intensity settings produce the desired escalation behavior.

## Related Terms

- **Supervision Strategy** -- the restart strategy that works alongside restart intensity
- [Supervisor](@/glossary/supervisor.md) -- the OTP process that enforces restart intensity
- **Runtime** -- the BEAM environment where supervision operates

## See Also

- [OTP Supervisor Documentation](https://hexdocs.pm/elixir/Supervisor.html)
- [PrismaticSupervisor Architecture](/architecture/)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
