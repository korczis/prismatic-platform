defmodule Mix.Tasks.Agents.DslList do
  @moduledoc """
  List all agents defined via the PrismaticAgents.DSL.

  ## Usage

      mix agents.dsl_list                    # List all DSL-defined agents
      mix agents.dsl_list --tier tactical    # Filter by tier
      mix agents.dsl_list --json             # JSON output

  """

  use Mix.Task

  @shortdoc "List DSL-defined agents"

  @impl Mix.Task
  @spec run(list()) :: :ok
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [tier: :string, capability: :string, json: :boolean]
      )

    agents = PrismaticAgents.DSL.Registry.list()

    agents =
      agents
      |> maybe_filter_tier(opts[:tier])
      |> maybe_filter_capability(opts[:capability])

    if opts[:json] do
      data =
        Enum.map(agents, fn a ->
          %{
            id: a.id,
            tier: a.tier,
            version: a.version,
            description: a.description,
            capabilities: a.capabilities,
            tools: a.tools,
            doctrines: a.doctrines,
            category: a.category,
            priority: a.priority
          }
        end)

      IO.puts(Jason.encode!(%{agents: data, count: length(data)}))
    else
      Mix.shell().info("DSL-Defined Agents (#{length(agents)}):")
      Mix.shell().info(String.duplicate("-", 60))

      Enum.each(agents, fn a ->
        Mix.shell().info("  #{a.id} [#{a.tier}] #{a.description}")

        Mix.shell().info(
          "    capabilities: #{Enum.join(Enum.map(a.capabilities, &to_string/1), ", ")}"
        )

        Mix.shell().info("")
      end)
    end

    :ok
  end

  @spec maybe_filter_tier([PrismaticAgents.DSL.AgentDefinition.t()], String.t() | nil) ::
          [PrismaticAgents.DSL.AgentDefinition.t()]
  defp maybe_filter_tier(agents, nil), do: agents

  defp maybe_filter_tier(agents, tier) do
    tier_atom = String.to_existing_atom(tier)
    Enum.filter(agents, &(&1.tier == tier_atom))
  end

  @spec maybe_filter_capability([PrismaticAgents.DSL.AgentDefinition.t()], String.t() | nil) ::
          [PrismaticAgents.DSL.AgentDefinition.t()]
  defp maybe_filter_capability(agents, nil), do: agents

  defp maybe_filter_capability(agents, cap) do
    cap_atom = String.to_existing_atom(cap)
    Enum.filter(agents, &(cap_atom in &1.capabilities))
  end
end
