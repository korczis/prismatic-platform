# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: OSINT core runner is a CLI entry point, IO.puts is intentional output.
#
defmodule PrismaticOsintCore.Runner do
  @moduledoc """
  OSINT MVP Runner - Entry point for hypothesis-driven investigations.

  ## Usage

  ```
  mix prismatic.osint.mvp --tenant t1 --case c42 --target domain#example.com
  ```

  ## Output

  - Tools available/unavailable
  - Hypotheses created
  - Evidence stream
  - Conflicts detected
  - Gate results
  - Final epistemic states
  """

  alias PrismaticOsintCore.Hypothesis
  alias PrismaticOsintCore.Hypothesis.{Conflict, Evidence}
  alias PrismaticOsintCore.Lifecycle.Engine, as: Lifecycle
  alias PrismaticOsintCore.Tools.Resolver

  require Logger

  @type run_opts :: [
          tenant_id: String.t(),
          case_id: String.t(),
          target: String.t(),
          tools: [String.t()],
          verbose: boolean()
        ]

  @type run_result :: %{
          hypotheses: [Hypothesis.t()],
          evidence: [Evidence.t()],
          conflicts: [Conflict.t()],
          gate_results: [map()],
          tool_status: map(),
          summary: map()
        }

  @doc """
  Run an OSINT investigation for the given target.

  ## Options

  - `:tenant_id` - Tenant identifier (required)
  - `:case_id` - Case identifier (required)
  - `:target` - Target in format "type#value" (required)
  - `:tools` - List of tools to use (default: all available)
  - `:verbose` - Print detailed output (default: false)
  """
  @spec run(run_opts()) :: run_result()
  def run(opts) do
    tenant_id = Keyword.fetch!(opts, :tenant_id)
    case_id = Keyword.fetch!(opts, :case_id)
    target = Keyword.fetch!(opts, :target)
    verbose = Keyword.get(opts, :verbose, false)

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("PRISMATIC OSINT MVP RUNNER")
    IO.puts(String.duplicate("=", 60))
    IO.puts("Tenant: #{tenant_id}")
    IO.puts("Case: #{case_id}")
    IO.puts("Target: #{target}")
    IO.puts(String.duplicate("-", 60))

    # Phase 1: Tool availability
    tool_status = check_tools(verbose)

    # Phase 2: Generate hypotheses
    hypotheses = generate_hypotheses(target, tenant_id, case_id, verbose)

    # Phase 3: Collect evidence
    {evidence, updated_hypotheses} = collect_evidence(hypotheses, tool_status, verbose)

    # Phase 4: Detect conflicts
    conflicts = detect_conflicts(evidence, verbose)

    # Phase 5: Gate evaluation
    {final_hypotheses, gate_results} =
      evaluate_gates(updated_hypotheses, evidence, conflicts, verbose)

    # Summary
    summary = generate_summary(final_hypotheses, evidence, conflicts, gate_results)
    print_summary(summary)

    %{
      hypotheses: final_hypotheses,
      evidence: evidence,
      conflicts: conflicts,
      gate_results: gate_results,
      tool_status: tool_status,
      summary: summary
    }
  end

  # Private functions

  defp check_tools(verbose) do
    IO.puts("\n📦 TOOL AVAILABILITY")
    IO.puts(String.duplicate("-", 40))

    summary = Resolver.availability_summary()

    if verbose do
      summary.tools
      |> Enum.sort_by(fn {name, _} -> name end)
      |> Enum.each(fn {name, info} ->
        status_icon = if info.status == :available, do: "✅", else: "❌"
        IO.puts("  #{status_icon} #{name}")
      end)
    end

    IO.puts("")
    IO.puts("  Available: #{summary.available}/#{summary.total}")
    IO.puts("  Unavailable: #{summary.unavailable}/#{summary.total}")

    summary
  end

  defp generate_hypotheses(target, tenant_id, case_id, verbose) do
    IO.puts("\n🎯 HYPOTHESIS GENERATION")
    IO.puts(String.duplicate("-", 40))

    # Parse target type
    {target_type, target_value} = parse_target(target)

    hypotheses =
      case target_type do
        "domain" -> generate_domain_hypotheses(target_value, tenant_id, case_id)
        "email" -> generate_email_hypotheses(target_value, tenant_id, case_id)
        "ip" -> generate_ip_hypotheses(target_value, tenant_id, case_id)
        "username" -> generate_username_hypotheses(target_value, tenant_id, case_id)
        _ -> generate_generic_hypotheses(target, tenant_id, case_id)
      end

    Enum.each(hypotheses, fn h ->
      IO.puts("  📌 #{h.id} [#{h.type}] #{h.subject}")
      if verbose and h.description, do: IO.puts("     \"#{h.description}\"")
    end)

    hypotheses
  end

  defp parse_target(target) do
    case String.split(target, "#", parts: 2) do
      [type, value] -> {type, value}
      [value] -> {"unknown", value}
    end
  end

  defp generate_domain_hypotheses(domain, tenant_id, case_id) do
    [
      Hypothesis.new(:existence, "domain##{domain}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "resolves(domain##{domain})?",
        description: "Does this domain resolve to an IP?",
        ttl_days: 7
      ),
      Hypothesis.new(:existence, "http##{domain}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "http_responds(domain##{domain})?",
        description: "Does this domain respond to HTTP requests?",
        ttl_days: 7
      ),
      Hypothesis.new(:identity, "owner##{domain}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "has_owner(domain##{domain})?",
        description: "Who owns this domain?",
        ttl_days: 30
      )
    ]
  end

  defp generate_email_hypotheses(email, tenant_id, case_id) do
    [
      Hypothesis.new(:existence, "email##{email}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "exists(email##{email})?",
        description: "Is this a valid email address?",
        ttl_days: 7
      ),
      Hypothesis.new(:identity, "person##{email}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "belongs_to(email##{email})?",
        description: "Who does this email belong to?",
        ttl_days: 30
      )
    ]
  end

  defp generate_ip_hypotheses(ip, tenant_id, case_id) do
    [
      Hypothesis.new(:existence, "ip##{ip}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "reachable(ip##{ip})?",
        description: "Is this IP reachable?",
        ttl_days: 1
      ),
      Hypothesis.new(:identity, "host##{ip}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "has_hostname(ip##{ip})?",
        description: "What hostname is associated with this IP?",
        ttl_days: 7
      )
    ]
  end

  defp generate_username_hypotheses(username, tenant_id, case_id) do
    [
      Hypothesis.new(:existence, "username##{username}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "exists_on_platform(username##{username})?",
        description: "Does this username exist on social platforms?",
        ttl_days: 7
      ),
      Hypothesis.new(:identity, "person##{username}",
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "belongs_to(username##{username})?",
        description: "Who uses this username?",
        ttl_days: 30
      )
    ]
  end

  defp generate_generic_hypotheses(target, tenant_id, case_id) do
    [
      Hypothesis.new(:existence, target,
        tenant_id: tenant_id,
        case_id: case_id,
        predicate: "exists(#{target})?",
        description: "Does this entity exist?",
        ttl_days: 7
      )
    ]
  end

  defp collect_evidence(hypotheses, tool_status, verbose) do
    IO.puts("\n🔍 EVIDENCE COLLECTION")
    IO.puts(String.duplicate("-", 40))

    {all_evidence, updated_hypotheses} =
      hypotheses
      |> Enum.map_reduce([], fn h, acc_evidence ->
        {evidence, updated_h} = collect_for_hypothesis(h, tool_status, verbose)
        {updated_h, acc_evidence ++ evidence}
      end)

    IO.puts("\n  Total evidence items: #{length(all_evidence)}")

    {all_evidence, updated_hypotheses}
  end

  defp collect_for_hypothesis(hypothesis, tool_status, verbose) do
    tools = select_tools_for_hypothesis(hypothesis.type)

    {evidence, updated_h} =
      tools
      |> Enum.reduce({[], hypothesis}, fn tool, {ev_acc, h} ->
        case collect_from_tool(tool, hypothesis, tool_status) do
          {:ok, evidence} ->
            if verbose, do: IO.puts("  ✓ #{tool}: #{evidence.predicate || "data collected"}")
            {ev_acc ++ [evidence], Lifecycle.process_evidence(h, evidence, []).hypothesis}

          {:tool_unavailable, signal} ->
            evidence =
              Evidence.tool_unavailable(hypothesis.id, tool, signal.required_version, signal.hint)

            if verbose, do: IO.puts("  ⚠ #{tool}: unavailable")
            {ev_acc ++ [evidence], h}
        end
      end)

    {evidence, updated_h}
  end

  defp select_tools_for_hypothesis(type) do
    case type do
      :existence -> ["httpx", "dig", "whois"]
      :identity -> ["theHarvester", "sherlock", "gh"]
      :relation -> ["amass", "subfinder"]
      :control -> ["whois", "dnsx"]
      :behavior -> ["nuclei", "httpx"]
      :risk -> ["nuclei", "nmap"]
    end
  end

  defp collect_from_tool(tool, hypothesis, tool_status) do
    case Map.get(tool_status.tools, tool) do
      %{status: :available} ->
        # MVP: Create mock evidence (real implementation would run tool)
        evidence =
          Evidence.new(
            hypothesis.id,
            tool,
            "mock_output",
            predicate: "#{tool}_ran(#{hypothesis.subject})",
            parsed_data: %{mock: true},
            trust: 0.1,
            supports: nil
          )

        {:ok, evidence}

      _ ->
        {:tool_unavailable,
         %{required_version: "latest", hint: "Run ./scripts/bootstrap_osint_tools.sh"}}
    end
  end

  defp detect_conflicts(evidence, verbose) do
    IO.puts("\n⚡ CONFLICT DETECTION")
    IO.puts(String.duplicate("-", 40))

    # MVP: Simple conflict detection based on contradictory supports
    conflicts =
      evidence
      |> Enum.group_by(& &1.hypothesis_id)
      |> Enum.flat_map(fn {hyp_id, ev_list} ->
        supporting = Enum.filter(ev_list, &(&1.supports == true))
        refuting = Enum.filter(ev_list, &(&1.supports == false))

        case {supporting, refuting} do
          {[_ | _], [_ | _]} ->
            evidence_ids = Enum.map(supporting ++ refuting, & &1.id)

            [
              Conflict.new(hyp_id, Enum.take(evidence_ids, 2), :direct,
                description: "Contradictory support values"
              )
            ]

          _ ->
            []
        end
      end)

    IO.puts("  Conflicts detected: #{length(conflicts)}")

    if verbose do
      Enum.each(conflicts, fn c ->
        IO.puts("  ⚠️ #{Conflict.to_dsl(c)}")
      end)
    end

    conflicts
  end

  defp evaluate_gates(hypotheses, evidence, conflicts, verbose) do
    IO.puts("\n🚪 TRINITY GATE EVALUATION")
    IO.puts(String.duplicate("-", 40))

    {final_hypotheses, gate_results} =
      hypotheses
      |> Enum.map_reduce([], fn h, acc ->
        hyp_evidence = Enum.filter(evidence, &(&1.hypothesis_id == h.id))
        hyp_conflicts = Enum.filter(conflicts, &(&1.hypothesis_id == h.id))

        result = Lifecycle.evaluate_gate(h, hyp_evidence, hyp_conflicts)

        if verbose and result.gate_result do
          IO.puts("  #{h.id}:")
          IO.puts("    Kuzu: #{result.gate_result.kuzu.decision}")
          IO.puts("    Prolog: #{result.gate_result.prolog.decision}")
          IO.puts("    Lean: #{result.gate_result.lean.decision}")
          IO.puts("    → Aggregate: #{result.gate_result.aggregate}")
        end

        {result.hypothesis, acc ++ [result.gate_result]}
      end)

    {final_hypotheses, gate_results}
  end

  defp generate_summary(hypotheses, evidence, conflicts, gate_results) do
    state_counts =
      hypotheses
      |> Enum.group_by(& &1.state)
      |> Enum.into(%{}, fn {k, v} -> {k, length(v)} end)

    decision_counts =
      gate_results
      |> Enum.filter(&(&1 != nil))
      |> Enum.group_by(& &1.aggregate)
      |> Enum.into(%{}, fn {k, v} -> {k, length(v)} end)

    %{
      total_hypotheses: length(hypotheses),
      total_evidence: length(evidence),
      total_conflicts: length(conflicts),
      states: state_counts,
      gate_decisions: decision_counts
    }
  end

  defp print_summary(summary) do
    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("📊 EPISTEMIC SUMMARY")
    IO.puts(String.duplicate("=", 60))
    IO.puts("")
    IO.puts("Hypotheses: #{summary.total_hypotheses}")
    IO.puts("Evidence items: #{summary.total_evidence}")
    IO.puts("Conflicts: #{summary.total_conflicts}")
    IO.puts("")
    IO.puts("State distribution:")

    Enum.each(summary.states, fn {state, count} ->
      IO.puts("  #{state}: #{count}")
    end)

    IO.puts("")
    IO.puts("Gate decisions:")

    Enum.each(summary.gate_decisions, fn {decision, count} ->
      IO.puts("  #{decision}: #{count}")
    end)

    IO.puts("")
    IO.puts("⚠️  Remember: This is EPISTEMIC UNCERTAINTY, not truth.")
    IO.puts(String.duplicate("=", 60))
  end
end
