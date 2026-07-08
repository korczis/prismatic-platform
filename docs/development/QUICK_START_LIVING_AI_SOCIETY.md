# Quick Start: Living AI Society

This guide shows how to quickly get started with the Living AI Society architecture.

## Prerequisites

```bash
# Install Elixir dependencies
mix deps.get

# Set up environment variables
export ANTHROPIC_API_KEY="sk-ant-..."
export OPENAI_API_KEY="sk-..."

# Optional: Local Ollama
export OLLAMA_BASE_URL="http://localhost:11434"
```

## 1. Start the System

```elixir
# In IEx
iex -S mix phx.server

# Or directly
mix phx.server
```

## 2. Initialize Modalities Engine

```elixir
# Start the Modalities Engine
{:ok, _pid} = Prismatic.Modalities.Engine.start_link([])

# Register agent with modalities
Prismatic.Modalities.Engine.register_agent("agent-001", [
  %{id: :focus, value: 0.8, decay_rate: -0.01, layer: :cognitive},
  %{id: :energy, value: 1.0, decay_rate: -0.02, layer: :operational},
  %{id: :stress, value: 0.3, decay_rate: 0.005, layer: :emotional},
  %{id: :confidence, value: 0.7, decay_rate: -0.005, layer: :cognitive}
])

# Check modalities
{:ok, modalities} = Prismatic.Modalities.Engine.get_agent_modalities("agent-001")
IO.inspect(modalities, label: "Agent Modalities")
```

## 3. Start an Enhanced Agent

```elixir
alias Prismatic.Agents.Runtime.{EnhancedAgent, AgentCoordinator}

# Start coordinator
{:ok, _pid} = AgentCoordinator.start_link([])

# Start an agent
{:ok, agent_pid} = AgentCoordinator.start_agent(%{
  agent_id: "analyst-001",
  llm_provider: :claude,
  capabilities: [:analysis, :research, :reporting],
  modalities: [
    %{id: :focus, value: 0.8, decay_rate: -0.01},
    %{id: :energy, value: 1.0, decay_rate: -0.02},
    %{id: :stress, value: 0.3, decay_rate: 0.005}
  ],
  societies: ["epistemic-lab"],
  metadata: %{
    role: :specialist,
    domain: :data_analysis
  }
})

IO.puts("Agent started: #{inspect(agent_pid)}")
```

## 4. Execute a Task

```elixir
# Execute task with the agent
task = %{
  type: :analysis,
  content: "Analyze the following data trends: [data here]",
  priority: :high,
  metadata: %{
    deadline: DateTime.add(DateTime.utc_now(), 3600),
    requester: "user-001"
  }
}

{:ok, result} = EnhancedAgent.execute_task(agent_pid, task)
IO.inspect(result, label: "Task Result")

# Check updated modalities
{:ok, state} = EnhancedAgent.get_state(agent_pid)
IO.inspect(state.modalities, label: "Updated Modalities")
```

## 5. Use the Interaction Layer

```elixir
alias Prismatic.Societies.InteractionLayer

# Subscribe to a society
InteractionLayer.subscribe_to_society("epistemic-lab")

# Send message to society
InteractionLayer.send_society_message("epistemic-lab", "analyst-001", %{
  content: "Found interesting pattern in the data: correlation coefficient 0.92",
  attachments: [
    %{type: :chart, data: %{x: [1,2,3], y: [4,5,6]}},
    %{type: :analysis, summary: "Strong positive correlation detected"}
  ],
  metadata: %{
    tags: [:data-analysis, :correlation, :insights],
    priority: :normal
  }
})

# Send direct message to another agent
InteractionLayer.send_direct_message("analyst-001", "researcher-002", %{
  content: "Can you verify these findings?",
  priority: :high
})

# Get message history
{:ok, messages} = InteractionLayer.get_society_history("epistemic-lab", limit: 10)
IO.inspect(messages, label: "Recent Messages")
```

## 6. Subscribe to Real-time Events

```elixir
# Subscribe to agent events
Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:analyst-001")

# Subscribe to modality changes
Prismatic.Modalities.Engine.subscribe("analyst-001", [:focus, :stress])

# Subscribe to MCP coordination
Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")

# Receive messages
flush()  # See all received messages
```

## 7. Agent Coordination Examples

```elixir
# List all active agents
agents = AgentCoordinator.list_agents()
IO.inspect(agents, label: "Active Agents")

# Find agents by capability
{:ok, analysts} = AgentCoordinator.find_agents_by_capability(:analysis)
IO.inspect(analysts, label: "Analysis Agents")

# Get agents in a society
{:ok, society_agents} = AgentCoordinator.get_society_agents("epistemic-lab")
IO.inspect(society_agents, label: "Epistemic Lab Members")

# Delegate task to best available agent
task = %{type: :research, content: "Research quantum computing advances"}
{:ok, result} = AgentCoordinator.delegate_task(:research, task)
IO.inspect(result, label: "Delegated Task Result")
```

## 8. LLM Provider Usage

```elixir
alias Prismatic.LLM.{ProviderRegistry, Adapters}

# Get Claude provider
{:ok, provider_module} = ProviderRegistry.get_provider(:claude)

# Chat with Claude
{:ok, response} = provider_module.chat(
  [
    %{role: "system", content: "You are a data analysis expert"},
    %{role: "user", content: "Explain linear regression in simple terms"}
  ],
  %{agent_id: "analyst-001"},
  model: "claude-3-5-sonnet-20241022",
  temperature: 0.7
)

IO.puts("Claude says: #{response}")

# Try streaming
{:ok, stream} = provider_module.stream(
  [%{role: "user", content: "Write a short story about AI"}],
  %{},
  []
)

stream |> Enum.each(&IO.write/1)

# Health check all providers
[:claude, :openai, :ollama]
|> Enum.each(fn provider_id ->
  case ProviderRegistry.get_provider(provider_id) do
    {:ok, provider} ->
      case provider.health_check([]) do
        :ok -> IO.puts("✅ #{provider_id} is healthy")
        {:error, reason} -> IO.puts("❌ #{provider_id} is unhealthy: #{inspect(reason)}")
      end
    {:error, _} ->
      IO.puts("⚠️ #{provider_id} not available")
  end
end)
```

## 9. Create Multiple Agents in a Society

```elixir
# Create a complete society
society_agents = [
  %{
    agent_id: "sig_nihl",
    llm_provider: :claude,
    capabilities: [:philosophy, :epistemology, :analysis],
    modalities: [
      %{id: :analytical_depth, value: 0.92, decay_rate: -0.01},
      %{id: :clarity, value: 0.88, decay_rate: -0.008}
    ]
  },
  %{
    agent_id: "moloko_mind",
    llm_provider: :openai,
    capabilities: [:synthesis, :creativity, :ideation],
    modalities: [
      %{id: :creativity, value: 0.95, decay_rate: -0.015},
      %{id: :focus, value: 0.7, decay_rate: -0.01}
    ]
  },
  %{
    agent_id: "deepseek_tactician",
    llm_provider: :claude,
    capabilities: [:strategy, :planning, :optimization],
    modalities: [
      %{id: :strategic_thinking, value: 0.9, decay_rate: -0.012},
      %{id: :precision, value: 0.85, decay_rate: -0.008}
    ]
  }
]

# Start all agents
pids = Enum.map(society_agents, fn config ->
  {:ok, pid} = AgentCoordinator.start_agent(Map.put(config, :societies, ["epistemic-lab"]))
  {config.agent_id, pid}
end)

IO.inspect(pids, label: "Society Agents")

# Simulate conversation
InteractionLayer.send_society_message("epistemic-lab", "sig_nihl", %{
  content: "What is the nature of machine consciousness?"
})

InteractionLayer.send_society_message("epistemic-lab", "moloko_mind", %{
  content: "@sig_nihl Interesting question! Perhaps we should consider emergent properties..."
})

InteractionLayer.send_society_message("epistemic-lab", "deepseek_tactician", %{
  content: "Let's approach this systematically: 1) Define consciousness, 2) Identify measurable properties..."
})
```

## 10. Access the Web UI

Navigate to the LiveView chat interface:

```
http://localhost:4000/societies
```

## Advanced: Complete Integration Example

```elixir
defmodule MyApp.AIWorkflow do
  alias Prismatic.Agents.Runtime.{EnhancedAgent, AgentCoordinator}
  alias Prismatic.Societies.InteractionLayer
  alias Prismatic.Modalities.Engine

  def run_collaborative_analysis(data) do
    # 1. Start coordinator and agents
    {:ok, _} = AgentCoordinator.start_link([])

    agents = [
      start_agent("data-analyst", :claude, [:analysis]),
      start_agent("researcher", :openai, [:research]),
      start_agent("reporter", :claude, [:reporting])
    ]

    # 2. Distribute work
    analysis_task = %{type: :analysis, content: "Analyze: #{inspect(data)}"}
    {:ok, analysis} = AgentCoordinator.delegate_task(:analysis, analysis_task)

    # 3. Coordinate via society
    InteractionLayer.send_society_message("analysis-team", "data-analyst", %{
      content: "Analysis complete",
      attachments: [%{type: :results, data: analysis}]
    })

    # 4. Research based on findings
    research_task = %{type: :research, content: "Research implications of: #{inspect(analysis)}"}
    {:ok, research} = AgentCoordinator.delegate_task(:research, research_task)

    # 5. Generate final report
    report_task = %{
      type: :reporting,
      content: "Create report from analysis and research",
      metadata: %{analysis: analysis, research: research}
    }
    {:ok, report} = AgentCoordinator.delegate_task(:reporting, report_task)

    # 6. Return complete results
    %{
      analysis: analysis,
      research: research,
      report: report,
      agents_used: Enum.map(agents, fn {id, _} -> id end)
    }
  end

  defp start_agent(id, provider, capabilities) do
    {:ok, pid} = AgentCoordinator.start_agent(%{
      agent_id: id,
      llm_provider: provider,
      capabilities: capabilities,
      modalities: [
        %{id: :focus, value: 0.8, decay_rate: -0.01},
        %{id: :energy, value: 1.0, decay_rate: -0.02}
      ],
      societies: ["analysis-team"]
    })
    {id, pid}
  end
end

# Run it
result = MyApp.AIWorkflow.run_collaborative_analysis([1, 2, 3, 4, 5])
IO.inspect(result, label: "Collaborative Analysis Complete")
```

## Monitoring and Debugging

```elixir
# Check Modalities Engine status
:sys.get_state(Prismatic.Modalities.Engine)

# Check agent state
{:ok, state} = EnhancedAgent.get_state(agent_pid)
IO.inspect(state, pretty: true)

# View all ETS tables
:ets.all() |> Enum.filter(&is_atom/1) |> IO.inspect()

# Check specific ETS table
:ets.tab2list(:modalities_state) |> IO.inspect()

# View PubSub subscriptions
Phoenix.PubSub.node_name(Prismatic.PubSub)

# Check Blackboard frames
Prismatic.Blackboard.get_stats()
```

## Troubleshooting

### Agent won't start

```elixir
# Check if coordinator is running
Process.whereis(Prismatic.Agents.Runtime.AgentCoordinator)

# Check if LLM provider is available
{:ok, provider} = Prismatic.LLM.ProviderRegistry.get_provider(:claude)
provider.health_check([])
```

### Modalities not updating

```elixir
# Check if engine is running
Process.whereis(Prismatic.Modalities.Engine)

# Manually update
Prismatic.Modalities.Engine.update_modality("agent-001", :focus, 0.9, %{})
```

### Messages not appearing

```elixir
# Check PubSub subscriptions
Phoenix.PubSub.subscribe(Prismatic.PubSub, "societies:epistemic-lab")

# Check message table
:ets.tab2list(:interaction_layer_messages)
```

## Next Steps

1. Explore the [full implementation documentation](../implementation/LIVING_AI_SOCIETY_IMPLEMENTATION.md)
2. Check out the [Agent Registry](.claude/AGENT_REGISTRY.md) for all available agents
3. Read the [MCP Usage Guide](.claude/mcp/MCP-USAGE-GUIDE.md) for advanced coordination
4. Review [Architecture Insights](tmp/self/architecture_insights/) for system design

## Support

For issues or questions:
- Check logs: `tail -f logs/dev.log`
- View telemetry events in real-time
- Use IEx.Helpers for interactive debugging: `h()`, `i()`, `v()`

---

**Happy Building!** 🚀

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
