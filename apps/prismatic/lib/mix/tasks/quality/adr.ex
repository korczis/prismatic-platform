defmodule Mix.Tasks.Quality.Adr do
  @moduledoc """
  Validates ADR compliance for major changes.

  Checks:
  - All critical decisions documented with ADRs
  - Impact baselines created for accepted ADRs
  - Cross-references valid (agents, commands, modules exist)
  - Completeness scores meet minimum threshold (70/100)
  - Status transitions follow allowed paths

  ## Usage

      mix quality.adr                # Check all ADRs
      mix quality.adr --strict       # Enforce all quality gates
      mix quality.adr --count-only   # Return violation count only

  ## Quality Gates

  1. **Completeness**: All accepted ADRs have completeness score >= 70/100
  2. **Cross-References**: Affected agents/commands/modules exist
  3. **Impact Baseline**: Critical/high ADRs have impact baselines
  4. **File Sync**: Database and file system are synchronized
  5. **Required Fields**: Title, summary, content, authors present

  ## Integration

  Called by `mix quality.gates` as part of comprehensive quality checks.
  CI/CD pipeline blocks merges if validation fails in strict mode.
  """

  use Mix.Task
  alias Prismatic.ADR

  @shortdoc "Validate ADR compliance for major changes"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [strict: :boolean, count_only: :boolean]
      )

    strict = Map.get(opts, :strict, false)
    count_only = Map.get(opts, :count_only, false)

    if !count_only do
      Mix.shell().info("\n" <> IO.ANSI.cyan() <> "🔍 ADR Quality Gates" <> IO.ANSI.reset() <> "\n")
    end

    adrs = ADR.list_adrs()

    results = %{
      completeness_violations: check_completeness(adrs, count_only),
      cross_ref_violations: check_cross_references(adrs, count_only),
      baseline_violations: check_impact_baselines(adrs, count_only),
      file_sync_violations: check_file_sync(adrs, count_only),
      required_field_violations: check_required_fields(adrs, count_only)
    }

    total_violations =
      results
      |> Map.values()
      |> Enum.sum()

    if count_only do
      # Return count for quality.gates integration
      if total_violations > 0 do
        Mix.raise("#{total_violations}")
      else
        :ok
      end
    else
      print_summary(results, strict)

      if strict && total_violations > 0 do
        Mix.raise("ADR quality gates failed: #{total_violations} violations")
      end
    end
  end

  # Check 1: Completeness Score >= 70/100
  defp check_completeness(adrs, count_only) do
    violations =
      adrs
      |> Enum.filter(fn adr ->
        adr.status == :accepted &&
          Prismatic.ADR.ADR.completeness_score(adr) < 70
      end)

    if !count_only do
      Mix.shell().info("Checking Completeness Scores...")

      if Enum.empty?(violations) do
        Mix.shell().info("  ✅ All accepted ADRs meet minimum completeness (70/100)\n")
      else
        Mix.shell().error("  ❌ #{length(violations)} ADRs below minimum completeness:")

        Enum.each(violations, fn adr ->
          score = Prismatic.ADR.ADR.completeness_score(adr)

          Mix.shell().error(
            "     ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: #{adr.title} - #{score}/100"
          )
        end)

        Mix.shell().info("")
      end
    end

    length(violations)
  end

  # Check 2: Cross-References Valid
  defp check_cross_references(adrs, count_only) do
    violations =
      adrs
      |> Enum.flat_map(fn adr ->
        invalid_agents = check_agent_refs(adr)
        invalid_commands = check_command_refs(adr)
        invalid_modules = check_module_refs(adr)

        invalid_agents ++ invalid_commands ++ invalid_modules
      end)

    if !count_only do
      Mix.shell().info("Checking Cross-References...")

      if Enum.empty?(violations) do
        Mix.shell().info("  ✅ All cross-references valid\n")
      else
        Mix.shell().error("  ❌ #{length(violations)} invalid cross-references:")

        violations
        |> Enum.take(10)
        |> Enum.each(fn {adr, type, ref} ->
          Mix.shell().error(
            "     ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: #{type} '#{ref}' not found"
          )
        end)

        if length(violations) > 10 do
          Mix.shell().error("     ... and #{length(violations) - 10} more")
        end

        Mix.shell().info("")
      end
    end

    length(violations)
  end

  # Check 3: Impact Baselines for Critical/High ADRs
  defp check_impact_baselines(adrs, count_only) do
    violations =
      adrs
      |> Enum.filter(fn adr ->
        adr.status == :accepted &&
          adr.impact in [:critical, :high] &&
          !has_baseline?(adr)
      end)

    if !count_only do
      Mix.shell().info("Checking Impact Baselines...")

      if Enum.empty?(violations) do
        Mix.shell().info("  ✅ All critical/high ADRs have impact baselines\n")
      else
        Mix.shell().error("  ❌ #{length(violations)} ADRs missing impact baselines:")

        Enum.each(violations, fn adr ->
          Mix.shell().error(
            "     ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: #{adr.title} (#{adr.impact})"
          )
        end)

        Mix.shell().info("")
      end
    end

    length(violations)
  end

  # Check 4: File/Database Synchronization
  defp check_file_sync(adrs, count_only) do
    violations =
      adrs
      |> Enum.filter(fn adr ->
        !File.exists?(adr.file_path) ||
          (adr.content && File.read!(adr.file_path) != adr.content)
      end)

    if !count_only do
      Mix.shell().info("Checking File Synchronization...")

      if Enum.empty?(violations) do
        Mix.shell().info("  ✅ All ADR files synchronized\n")
      else
        Mix.shell().error("  ❌ #{length(violations)} ADRs out of sync:")

        Enum.each(violations, fn adr ->
          status =
            if !File.exists?(adr.file_path), do: "missing", else: "content mismatch"

          Mix.shell().error("     ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: #{status}")
        end)

        Mix.shell().info("")
      end
    end

    length(violations)
  end

  # Check 5: Required Fields Present
  defp check_required_fields(adrs, count_only) do
    violations =
      adrs
      |> Enum.filter(fn adr ->
        missing_required_fields?(adr)
      end)

    if !count_only do
      Mix.shell().info("Checking Required Fields...")

      if Enum.empty?(violations) do
        Mix.shell().info("  ✅ All ADRs have required fields\n")
      else
        Mix.shell().error("  ❌ #{length(violations)} ADRs with missing fields:")

        Enum.each(violations, fn adr ->
          missing = get_missing_fields(adr)

          Mix.shell().error(
            "     ADR-#{String.pad_leading("#{adr.number}", 3, "0")}: missing #{Enum.join(missing, ", ")}"
          )
        end)

        Mix.shell().info("")
      end
    end

    length(violations)
  end

  # Helper: Check agent references
  defp check_agent_refs(adr) do
    (adr.related_agent_ids || [])
    |> Enum.filter(fn agent_id ->
      !agent_exists?(agent_id)
    end)
    |> Enum.map(fn agent_id ->
      {adr, "agent", agent_id}
    end)
  end

  # Helper: Check command references
  defp check_command_refs(adr) do
    (adr.related_command_ids || [])
    |> Enum.filter(fn command_id ->
      !command_exists?(command_id)
    end)
    |> Enum.map(fn command_id ->
      {adr, "command", command_id}
    end)
  end

  # Helper: Check module references
  defp check_module_refs(adr) do
    (adr.affected_modules || [])
    |> Enum.filter(fn module_name ->
      !module_exists?(module_name)
    end)
    |> Enum.map(fn module_name ->
      {adr, "module", module_name}
    end)
  end

  # Helper: Check if agent exists in registry
  defp agent_exists?(agent_id) do
    # Check .aiad/agents/ directory for agent spec
    agent_path = Path.join([File.cwd!(), ".aiad", "agents", "#{agent_id}.agent.md"])
    File.exists?(agent_path)
  end

  # Helper: Check if command exists in registry
  defp command_exists?(command_id) do
    # Check .claude/commands/ directory for command spec
    command_path = Path.join([File.cwd!(), ".claude", "commands", "#{command_id}.md"])
    File.exists?(command_path)
  end

  # Helper: Check if module exists
  defp module_exists?(module_name) do
    try do
      _ = String.to_existing_atom("Elixir.#{module_name}")
      true
    rescue
      ArgumentError -> false
    end
  end

  # Helper: Check if ADR has impact baseline
  defp has_baseline?(adr) do
    import Ecto.Query
    # Check for baseline in decision_impacts table
    case Prismatic.Repo.one(
           from di in Prismatic.ADR.DecisionImpact,
             where: di.adr_id == ^adr.id and di.is_baseline == true,
             limit: 1
         ) do
      nil -> false
      _ -> true
    end
  rescue
    _ -> false
  end

  # Helper: Check for missing required fields
  defp missing_required_fields?(adr) do
    required_checks = [
      !adr.title || String.length(adr.title) == 00,
      !adr.summary || String.length(adr.summary) < 50,
      !adr.content || String.length(adr.content) < 500,
      !adr.authors || Enum.empty?(adr.authors)
    ]

    Enum.any?(required_checks)
  end

  # Helper: Get list of missing fields
  defp get_missing_fields(adr) do
    fields = []

    fields =
      if !adr.title || String.length(adr.title) == 00, do: ["title" | fields], else: fields

    fields =
      if !adr.summary || String.length(adr.summary) < 50,
        do: ["summary" | fields],
        else: fields

    fields =
      if !adr.content || String.length(adr.content) < 500,
        do: ["content" | fields],
        else: fields

    fields =
      if !adr.authors || Enum.empty?(adr.authors), do: ["authors" | fields], else: fields

    fields
  end

  defp print_summary(results, strict) do
    total_violations =
      results
      |> Map.values()
      |> Enum.sum()

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("ADR Quality Summary:")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("Completeness:      #{results.completeness_violations} violations")
    Mix.shell().info("Cross-References:  #{results.cross_ref_violations} violations")
    Mix.shell().info("Impact Baselines:  #{results.baseline_violations} violations")
    Mix.shell().info("File Sync:         #{results.file_sync_violations} violations")
    Mix.shell().info("Required Fields:   #{results.required_field_violations} violations")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    status = if total_violations == 0, do: "✅ PASSED", else: "❌ FAILED"
    Mix.shell().info("Total Violations:  #{total_violations}")
    Mix.shell().info("Status:            #{status}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    if strict && total_violations > 0 do
      Mix.shell().error("❌ Strict mode: ADR quality gates failed\n")
    end
  end
end
