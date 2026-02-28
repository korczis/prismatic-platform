#!/usr/bin/env elixir

# Load all agent specifications and test discovery
IO.puts("🚀 Loading Agent Ecosystem...")
IO.puts("")

# Load all agents
{:ok, count} = PrismaticAgents.Runtime.Loader.load_all_agents()
IO.puts("✅ Successfully loaded #{count} agent specifications")
IO.puts("")

# Get all registered agents
{:ok, agents} = PrismaticAgents.Registry.list_all_agents()
IO.puts("📊 Total registered agents: #{length(agents)}")
IO.puts("")

# Group by type
agents_by_type = Enum.group_by(agents, & &1.type)
IO.puts("📈 Agents by type:")
agents_by_type
|> Enum.sort_by(fn {_type, agents} -> length(agents) end, :desc)
|> Enum.each(fn {type, type_agents} ->
  IO.puts("  #{type}: #{length(type_agents)} agents")
end)
IO.puts("")

# Sample agents
IO.puts("🔍 Sample agents:")
agents
|> Enum.take(15)
|> Enum.each(fn agent ->
  caps = Enum.join(agent.capabilities, ", ")
  IO.puts("  - #{agent.id} (#{agent.type})")
  IO.puts("    Capabilities: #{caps}")
end)

if length(agents) > 15 do
  IO.puts("  ... and #{length(agents) - 15} more agents")
end

IO.puts("")
IO.puts("🎉 Agent ecosystem fully operational!")
