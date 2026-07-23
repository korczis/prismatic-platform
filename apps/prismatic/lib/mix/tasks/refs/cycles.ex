defmodule Mix.Tasks.Refs.Cycles do
  @moduledoc """
  Scans every cycle-relevant edge type (`cycle_policy: :forbidden` or
  `:detect`) for cycles already present in the graph — a defensive,
  whole-graph audit distinct from the pre-insert check `Edge.create/1`
  already performs on every new edge. Useful after any bulk import or
  manual data change that bypassed `Edge.create/1`.

  `:forbidden` cycles are reported as errors (exit non-zero); `:detect`
  cycles are reported as warnings (the type's own policy is "surface
  these, don't block them").

  ## Usage

      mix refs.cycles
      mix refs.cycles --json
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.{EdgeType, Resolver}

  @shortdoc "Scan for cycles in cycle-relevant edge types"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} = OptionParser.parse(args, strict: [json: :boolean])

    findings =
      EdgeType.all_types()
      |> Enum.filter(&(EdgeType.cycle_policy(&1) in [:forbidden, :detect]))
      |> Enum.map(fn type ->
        {:ok, result} = Resolver.find_cycles(type)
        {type, EdgeType.cycle_policy(type), result}
      end)
      |> Enum.reject(fn {_type, _policy, result} -> result.cycles == [] end)

    if opts[:json] do
      Mix.shell().info(Jason.encode!(json_payload(findings)))
    else
      report(findings)
    end

    if Enum.any?(findings, fn {_type, policy, _result} -> policy == :forbidden end) do
      exit({:shutdown, 1})
    end
  end

  defp json_payload(findings) do
    Enum.map(findings, fn {type, policy, result} ->
      %{
        edge_type: type,
        cycle_policy: policy,
        cycle_count: length(result.cycles),
        truncated: result.truncated
      }
    end)
  end

  defp report([]), do: Mix.shell().info("no cycles found in any cycle-relevant edge type.")

  defp report(findings) do
    Enum.each(findings, fn {type, policy, result} ->
      severity = if policy == :forbidden, do: "ERROR", else: "WARNING"

      Mix.shell().info(
        "#{severity} [#{type}, policy=#{policy}]: #{length(result.cycles)} cycle(s)#{if result.truncated, do: " (scan truncated)", else: ""}"
      )
    end)
  end
end
