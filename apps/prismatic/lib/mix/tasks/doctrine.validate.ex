defmodule Mix.Tasks.Doctrine.Validate do
  @shortdoc "Validate universal doctrine compliance (3NL+NMND+NWB+FLLM+M5M+NCLB)"

  @moduledoc """
  Universal Doctrine Validation - 3NL+NMND+NWB+FLLM+M5M+NCLB

  > #### DEPRECATED — use `mix check.doctrines` instead {: .warning}
  >
  > This task has **no working detectors**. Every check it advertises is
  > registered as `:not_implemented` (see `detectors/0`), so it can report
  > "not checked" but it can never report a violation, and it must never be
  > read as evidence of compliance.
  >
  > The real, enforced implementations of NMND, NWB, FLLM, M5M and NCLB live in
  > `Mix.Tasks.Check.Doctrines` (`apps/prismatic/lib/mix/tasks/check/doctrines/`)
  > and are wired into the `check.precommit` and `check.ci` aliases in the root
  > `mix.exs`. Use those:
  >
  >     mix check.doctrines --pillar nmnd,nwb,fllm,m5m,nclb
  >
  > 3NL is an architectural principle with no static checker anywhere in the
  > tree, by design.
  >
  > This task is retained only so that existing references
  > (`just validate-doctrine-universal`) keep resolving. It is a candidate for
  > removal; the detectors here are deliberately *not* implemented, because a
  > second implementation of an already-enforced pillar would be a diverging
  > detector that can disagree with the enforced one.

  Validates compliance with all six pillars of the universal platform doctrine,
  ensuring complete adherence to the integrated framework.

  ## Usage

      mix doctrine.validate                 # Validate all doctrine pillars
      mix doctrine.validate --pillar <name> # Validate specific doctrine pillar
      mix doctrine.validate --fix           # No-op (see Options)
      mix doctrine.validate --strict        # Strict mode with zero tolerance
      mix doctrine.validate --report        # Generate comprehensive compliance report

  ## Doctrine Pillars

      3NL    - Three-Nested-Loops Architecture (Logic, Neural, Linguistic layers)
      NMND   - No Mercy, No Doubts Execution (Zero tolerance, decisive action)
      NWB    - No Way Back Permanence (Permanent solutions, no rollbacks)
      FLLM   - Flowbite LLM Design System (Universal UI/UX compliance)
      M5M    - Max 5 Minutes Discipline (Granular execution, mandatory breaks)
      NCLB   - No Claim Left Behind (Evidence-based validation)

  ## Options

      --pillar <name>        # Validate specific pillar: 3nl, nmnd, nwb, fllm, m5m, nclb
      --fix                  # No-op: no detector here is implemented, so there is
                             # nothing to remediate. Reports this and changes nothing.
      --strict               # Strict mode: fail on any non-critical violations
      --report               # Generate detailed compliance report
      --format <format>      # Output format: table, json, csv (default: table)
      --verbose              # Show detailed validation information
      --dry-run              # Show what would be validated without executing

  ## Examples

      # Complete doctrine compliance validation
      mix doctrine.validate

      # Validate only NCLB compliance
      mix doctrine.validate --pillar nclb

      # Strict validation with auto-fix
      mix doctrine.validate --strict --fix

      # Generate JSON compliance report
      mix doctrine.validate --report --format json

  ## Exit Codes

      0  - Full doctrine compliance (every detector in scope ran and was clean)
      1  - Some violations found
      2  - Critical violations (session termination level)
      3  - System configuration error
      4  - Validation incomplete: one or more detectors are not implemented,
           so compliance could not be established either way

  Exit code 0 requires that every detector in scope actually ran. Because all
  detectors are currently `:not_implemented`, this task cannot return 0.

  """
  use Mix.Task

  @doctrine_pillars [
    {"3NL", "Three-Nested-Loops Architecture"},
    {"NMND", "No Mercy, No Doubts Execution"},
    {"NWB", "No Way Back Permanence"},
    {"FLLM", "Flowbite LLM Design System"},
    {"M5M", "Max 5 Minutes Discipline"},
    {"NCLB", "No Claim Left Behind"}
  ]

  # Detector inventory.
  #
  # This is the single source of truth for what this task can and cannot check.
  # Each entry is `{detector_name, status}` where status is one of:
  #
  #   {:implemented, fun}  - `fun/0` returns a list of violation strings
  #   {:not_implemented, replacement}
  #                        - no detector exists here; `replacement` names the
  #                          command that actually enforces this rule, or nil
  #                          if nothing enforces it anywhere
  #
  # Every detector is currently `:not_implemented`. They were previously ten
  # `defp contains_x?, do: false` predicates plus six helpers that returned a
  # bare `[]`, under a comment reading "Simulation functions (would be replaced
  # with real checks in production)". That shape is indistinguishable, at the
  # output, from "checked and found clean" - which is precisely the failure this
  # registry exists to prevent. An unimplemented detector must report that it
  # did not check, never that the code is fine.
  #
  # These are deliberately left unimplemented rather than filled in: NMND, NWB,
  # FLLM, M5M and NCLB are already enforced by `mix check.doctrines`, and a
  # second implementation would be a diverging detector.
  @detectors %{
    "3NL" => [
      {"logic layer: logical inconsistencies", {:not_implemented, nil}},
      {"logic layer: algorithm errors", {:not_implemented, nil}},
      {"neural layer: AI/ML component violations", {:not_implemented, nil}},
      {"linguistic layer: documentation quality", {:not_implemented, nil}}
    ],
    "NMND" => [
      {"placeholders in lib/ code", {:not_implemented, "mix check.doctrines --pillar nmnd"}},
      {"test coverage", {:not_implemented, nil}},
      {"shortcut markers in lib/ code", {:not_implemented, "mix check.doctrines --pillar nmnd"}}
    ],
    "NWB" => [
      {"temporary solutions", {:not_implemented, "mix check.doctrines --pillar nwb"}},
      {"rollback mechanisms", {:not_implemented, "mix check.doctrines --pillar nwb"}},
      {"backwards compatibility", {:not_implemented, "mix check.doctrines --pillar nwb"}}
    ],
    "FLLM" => [
      {"non-Flowbite components", {:not_implemented, "mix check.doctrines --pillar fllm"}},
      {"design system adherence", {:not_implemented, "mix check.doctrines --pillar fllm"}},
      {"documentation standards", {:not_implemented, "mix check.doctrines --pillar docs"}}
    ],
    "M5M" => [
      {"task granularity", {:not_implemented, "mix check.doctrines --pillar m5m"}},
      {"break compliance", {:not_implemented, nil}},
      {"progress tracking", {:not_implemented, nil}}
    ],
    "NCLB" => [
      # This previously shelled out to `mix nclb.validate`, a task that does not
      # exist anywhere in the repository. The call raised Mix.NoTaskError on
      # every run and was swallowed by a bare rescue.
      {"platform claim evidence", {:not_implemented, "mix check.doctrines --pillar nclb"}}
    ]
  }

  @switches [
    pillar: :string,
    fix: :boolean,
    strict: :boolean,
    report: :boolean,
    format: :string,
    verbose: :boolean,
    dry_run: :boolean,
    help: :boolean
  ]

  @aliases [
    p: :pillar,
    f: :fix,
    s: :strict,
    r: :report,
    v: :verbose,
    d: :dry_run,
    h: :help
  ]

  def run(args) do
    {opts, args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if opts[:help] do
      show_help()
    else
      # Ensure application is started
      Mix.Task.run("app.start")

      case perform_doctrine_validation(opts, args) do
        {:ok, results} ->
          display_results(results, opts)
          determine_exit_code(results, opts)

        {:error, reason} ->
          Mix.shell().error("❌ Doctrine validation failed: #{reason}")
          System.halt(3)
      end
    end
  end

  # Main validation logic

  defp perform_doctrine_validation(opts, _args) do
    print_header("Universal Doctrine Validation", opts)
    print_doctrine_overview(opts)

    validation_scope = determine_validation_scope(opts)
    validation_config = build_validation_config(opts)

    if opts[:dry_run] do
      perform_dry_run_validation(validation_scope, opts)
    else
      perform_actual_validation(validation_scope, validation_config, opts)
    end
  rescue
    # The concrete raise surface of the validation path: Map.fetch!/2 on the
    # detector registry (KeyError), File.write!/2 for the JSON report
    # (File.Error), and Jason.encode!/2 (EncodeError / Protocol.UndefinedError).
    e in [KeyError, File.Error, Jason.EncodeError, Protocol.UndefinedError] ->
      {:error, "Doctrine validation execution failed: #{inspect(e)}"}
  end

  defp print_doctrine_overview(opts) do
    if opts[:format] != "json" do
      Mix.shell().info("🏛️  Universal Doctrine: 3NL+NMND+NWB+FLLM+M5M+NCLB")
      Mix.shell().info("    Authority: ARCHER SUPREME (COSMIC CLEARANCE)")
      Mix.shell().info("    Compliance: ULTRA-MANDATORY")
      Mix.shell().info("    Scope: Universal Platform")
      Mix.shell().info("")
    end
  end

  defp determine_validation_scope(opts) do
    if opts[:pillar] do
      pillar_name = String.upcase(opts[:pillar])

      if pillar_exists?(pillar_name) do
        {:pillar, pillar_name}
      else
        available_pillars = Enum.map(@doctrine_pillars, fn {name, _} -> name end)
        Mix.shell().error("❌ Unknown pillar: #{pillar_name}")
        Mix.shell().error("Available pillars: #{Enum.join(available_pillars, ", ")}")
        System.halt(3)
      end
    else
      :all
    end
  end

  defp pillar_exists?(pillar_name) do
    Enum.any?(@doctrine_pillars, fn {name, _} -> name == pillar_name end)
  end

  defp build_validation_config(opts) do
    %{
      enable_auto_fix: opts[:fix] || false,
      strict_mode: opts[:strict] || false,
      generate_report: opts[:report] || false,
      verbose_output: opts[:verbose] || false,
      output_format: opts[:format] || "table"
    }
  end

  # Dry run implementation

  defp perform_dry_run_validation(scope, opts) do
    Mix.shell().info("🔍 DRY RUN: Doctrine Validation Analysis")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    case scope do
      {:pillar, pillar_name} ->
        Mix.shell().info("Would validate doctrine pillar: #{pillar_name}")
        analyze_pillar_dry_run(pillar_name, opts)

      :all ->
        Mix.shell().info("Would validate all doctrine pillars")
        analyze_all_pillars_dry_run(opts)
    end

    {:ok, %{status: :dry_run_completed, scope: scope}}
  end

  defp analyze_pillar_dry_run(pillar_name, opts) do
    {_, description} = Enum.find(@doctrine_pillars, fn {name, _} -> name == pillar_name end)
    Mix.shell().info("  Pillar: #{pillar_name} - #{description}")

    case pillar_name do
      "3NL" ->
        analyze_3nl_dry_run(opts)

      "NMND" ->
        analyze_nmnd_dry_run(opts)

      "NWB" ->
        analyze_nwb_dry_run(opts)

      "FLLM" ->
        analyze_fllm_dry_run(opts)

      "M5M" ->
        analyze_m5m_dry_run(opts)

      "NCLB" ->
        analyze_nclb_dry_run(opts)
    end
  end

  defp analyze_all_pillars_dry_run(opts) do
    Enum.each(@doctrine_pillars, fn {name, description} ->
      Mix.shell().info("  #{name}: #{description}")

      if opts[:verbose] do
        analyze_pillar_dry_run(name, opts)
      end
    end)
  end

  defp analyze_3nl_dry_run(_opts) do
    Mix.shell().info("    Would validate three-nested-loops architecture")
    Mix.shell().info("      • L1: Logic Layer compliance")
    Mix.shell().info("      • L2: Neural Layer compliance")
    Mix.shell().info("      • L3: Linguistic Layer compliance")
  end

  defp analyze_nmnd_dry_run(_opts) do
    Mix.shell().info("    Would validate no mercy, no doubts execution")
    Mix.shell().info("      • Zero tolerance enforcement checks")
    Mix.shell().info("      • Test coverage validation (100% required)")
    Mix.shell().info("      • Shortcut detection (none permitted)")
  end

  defp analyze_nwb_dry_run(_opts) do
    Mix.shell().info("    Would validate no way back permanence")
    Mix.shell().info("      • Permanent solution architecture")
    Mix.shell().info("      • Rollback prevention validation")
    Mix.shell().info("      • Progressive enhancement verification")
  end

  defp analyze_fllm_dry_run(_opts) do
    Mix.shell().info("    Would validate Flowbite LLM compliance")
    Mix.shell().info("      • UI component pattern validation")
    Mix.shell().info("      • Design system adherence")
    Mix.shell().info("      • Documentation standards compliance")
  end

  defp analyze_m5m_dry_run(_opts) do
    Mix.shell().info("    Would validate max 5 minutes discipline")
    Mix.shell().info("      • Task granularity validation")
    Mix.shell().info("      • Break compliance monitoring")
    Mix.shell().info("      • Progress tracking verification")
  end

  defp analyze_nclb_dry_run(_opts) do
    Mix.shell().info("    Would validate no claim left behind")
    Mix.shell().info("      • Platform claim evidence validation")
    Mix.shell().info("      • Documentation accuracy verification")
    Mix.shell().info("      • Cross-platform consistency checks")
  end

  # Actual validation implementation

  defp perform_actual_validation(scope, config, opts) do
    Mix.shell().info("🚀 Starting Universal Doctrine Validation...")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

    validation_start_time = System.monotonic_time(:millisecond)

    # Execute validation based on scope.
    #
    # Both `validate_single_pillar/3` and `validate_all_pillars/2` return
    # `{:ok, map}` unconditionally - neither has an `{:error, _}` return path
    # (an unknown pillar name raises CaseClauseError instead). The former
    # `case validation_results do {:ok, _} -> ...; {:error, reason} -> ... end`
    # here therefore carried an unreachable clause, which Elixir's type checker
    # reports as a typing violation. Errors are surfaced by the `rescue` in
    # `perform_doctrine_validation/2` instead.
    {:ok, results} =
      case scope do
        {:pillar, pillar_name} ->
          validate_single_pillar(pillar_name, config, opts)

        :all ->
          validate_all_pillars(config, opts)
      end

    validation_end_time = System.monotonic_time(:millisecond)
    duration_ms = validation_end_time - validation_start_time

    final_results =
      Map.merge(results, %{
        validation_duration_ms: duration_ms,
        scope: scope,
        config: config
      })

    # Apply auto-fixes if requested
    if config.enable_auto_fix do
      apply_auto_fixes(final_results, opts)
    end

    # Generate report if requested
    if config.generate_report do
      generate_compliance_report(final_results, opts)
    end

    {:ok, final_results}
  end

  defp validate_single_pillar(pillar_name, _config, opts) do
    if opts[:verbose] do
      Mix.shell().info("🔍 Validating doctrine pillar: #{pillar_name}")
    end

    validate_pillar(pillar_name)
  end

  @doc """
  Registry-driven validation of a single pillar.

  Every pillar takes the same path: consult `detectors/0`, run whatever is
  implemented, and report everything else as explicitly unchecked. There is no
  code path by which an unimplemented detector contributes to a compliant
  result — that is the whole point of this function, and it is public so that
  the property can be tested directly.
  """
  @spec validate_pillar(String.t()) :: {:ok, map()}
  def validate_pillar(pillar_name) do
    detectors = Map.fetch!(@detectors, pillar_name)

    {implemented, unimplemented} =
      Enum.split_with(detectors, fn {_name, status} -> match?({:implemented, _}, status) end)

    violations =
      Enum.flat_map(implemented, fn {name, {:implemented, fun}} ->
        Enum.map(fun.(), &"#{pillar_name}: #{name}: #{&1}")
      end)

    unchecked =
      Enum.map(unimplemented, fn {name, {:not_implemented, replacement}} ->
        %{detector: name, replacement: replacement}
      end)

    {:ok,
     %{
       pillar: pillar_name,
       status: pillar_status(violations, implemented, unchecked),
       compliance_score: pillar_compliance_percent(violations, implemented, unchecked),
       critical_violations: count_severity(violations, "critical"),
       major_violations: count_severity(violations, "major"),
       violations: violations,
       unchecked: unchecked,
       detectors_total: length(detectors),
       detectors_run: length(implemented)
     }}
  end

  defp pillar_status(violations, implemented, unchecked) do
    cond do
      violations != [] -> :violations
      unchecked == [] -> :compliant
      implemented == [] -> :not_implemented
      true -> :partial
    end
  end

  # A compliance score is a claim about the codebase. It can only be computed
  # from detectors that actually ran, so an incomplete run has no score at all
  # rather than a flattering one.
  defp pillar_compliance_percent(_violations, _implemented, unchecked) when unchecked != [],
    do: nil

  defp pillar_compliance_percent(violations, implemented, _unchecked) do
    compliance_percent_of(violations, length(implemented))
  end

  defp count_severity(violations, severity) do
    Enum.count(violations, &String.contains?(&1, severity))
  end

  @doc """
  Detector inventory for this task, keyed by pillar name.

  Exposed so that tests can assert the invariant that an unimplemented detector
  never contributes to a compliant result.
  """
  @spec detectors() :: %{optional(String.t()) => [{String.t(), tuple()}]}
  def detectors, do: @detectors

  @doc """
  Names of the detectors for `pillar` that are not implemented.
  """
  @spec unimplemented_detectors(String.t()) :: [String.t()]
  def unimplemented_detectors(pillar) do
    @detectors
    |> Map.get(pillar, [])
    |> Enum.filter(fn {_name, status} -> match?({:not_implemented, _}, status) end)
    |> Enum.map(fn {name, _status} -> name end)
  end

  defp validate_all_pillars(config, opts) do
    if opts[:verbose] do
      Mix.shell().info("🔍 Validating all doctrine pillars...")
    end

    pillar_results =
      Enum.map(@doctrine_pillars, fn {name, _} ->
        if opts[:verbose] do
          Mix.shell().info("  🔍 Validating #{name}...")
        end

        # `validate_single_pillar/3` dispatches to the per-pillar validators,
        # every one of which returns `{:ok, map}` - it has no `{:error, _}`
        # return path (an unknown pillar name raises CaseClauseError instead).
        # The former `{:error, reason}` clause here was therefore unreachable,
        # which Elixir's type checker reports as a typing violation.
        {:ok, result} = validate_single_pillar(name, config, opts)
        {name, result}
      end)

    # Aggregate results
    all_results = Map.new(pillar_results)

    total_pillars = length(@doctrine_pillars)

    # Only a pillar whose detectors all ran and were clean counts as compliant.
    # This used to read `result[:compliance_score] >= 95`, which is a trap now
    # that an incomplete pillar scores `nil`: under Elixir term ordering every
    # atom sorts above every number, so `nil >= 95` is `true` and an entirely
    # unchecked pillar would have counted itself compliant.
    compliant_pillars =
      Enum.count(pillar_results, fn {_, result} -> result[:status] == :compliant end)

    unchecked_detectors =
      Enum.reduce(pillar_results, 0, fn {_, result}, acc ->
        acc + length(result[:unchecked] || [])
      end)

    critical_violations =
      Enum.count(pillar_results, fn {_, result} ->
        result[:critical_violations] > 0
      end)

    major_violations =
      Enum.count(pillar_results, fn {_, result} ->
        result[:major_violations] > 0
      end)

    # An overall percentage is only meaningful once everything has been checked.
    overall_compliance =
      cond do
        unchecked_detectors > 0 -> nil
        total_pillars > 0 -> compliant_pillars / total_pillars * 100
        true -> 0.0
      end

    {:ok,
     %{
       pillar_results: all_results,
       total_pillars: total_pillars,
       compliant_pillars: compliant_pillars,
       unchecked_detectors: unchecked_detectors,
       overall_compliance: overall_compliance,
       critical_violations: critical_violations,
       major_violations: major_violations,
       validation_summary: build_validation_summary(pillar_results)
     }}
  end

  # Helper functions

  defp compliance_percent_of(violations, max_possible_violations) do
    if max_possible_violations == 0 do
      100
    else
      violation_count = length(violations)
      score = (max_possible_violations - violation_count) / max_possible_violations * 100
      max(0, score) |> Float.round(1)
    end
  end

  defp build_validation_summary(pillar_results) do
    total_violations =
      Enum.reduce(pillar_results, 0, fn {_, result}, acc ->
        acc + length(result[:violations] || [])
      end)

    unchecked_count = total_unchecked(pillar_results)

    # Averaging a score across pillars that were never scored would invent a
    # number. Only pillars that actually produced a score contribute.
    scored = for {_, result} <- pillar_results, is_number(result[:compliance_score]), do: result

    avg_compliance =
      if scored == [] do
        nil
      else
        Float.round(Enum.sum(Enum.map(scored, & &1.compliance_score)) / length(scored), 1)
      end

    %{
      total_violations: total_violations,
      total_unchecked: unchecked_count,
      average_compliance: avg_compliance,
      overall_status: determine_overall_status(pillar_results)
    }
  end

  defp total_unchecked(pillar_results) do
    Enum.reduce(pillar_results, 0, fn {_, result}, acc ->
      acc + length(result[:unchecked] || [])
    end)
  end

  defp determine_overall_status(pillar_results) do
    critical_count =
      Enum.reduce(pillar_results, 0, fn {_, result}, acc ->
        acc + (result[:critical_violations] || 0)
      end)

    major_count =
      Enum.reduce(pillar_results, 0, fn {_, result}, acc ->
        acc + (result[:major_violations] || 0)
      end)

    cond do
      critical_count > 0 -> :critical_violations
      major_count > 0 -> :major_violations
      # An incomplete run is never "compliant". Silence from a detector that
      # was never written is not evidence of anything.
      total_unchecked(pillar_results) > 0 -> :not_implemented
      true -> :compliant
    end
  end

  # `--fix` used to print two messages under `--verbose` and otherwise do
  # nothing at all, silently. There is nothing here to fix: no detector is
  # implemented, so nothing can have been detected, and auto-remediating rules
  # that were never checked would be guesswork. This says so plainly instead.
  defp apply_auto_fixes(results, _opts) do
    Mix.shell().info("")
    Mix.shell().info("🔧 --fix requested, but no auto-fix is available from this task.")

    Mix.shell().info(
      "   #{unchecked_summary(results)} detector(s) are not implemented, so there is nothing to remediate."
    )

    Mix.shell().info("   Nothing was modified. Run `mix check.doctrines` for enforced pillars.")
  end

  defp unchecked_summary(results) do
    Map.get(results, :unchecked_detectors) || length(Map.get(results, :unchecked, []))
  end

  defp generate_compliance_report(results, opts) do
    if opts[:verbose] do
      Mix.shell().info("📊 Generating doctrine compliance report...")
    end

    report_data = %{
      timestamp: DateTime.utc_now(),
      duration_ms: results.validation_duration_ms,
      overall_compliance: results.overall_compliance,
      pillar_results: results.pillar_results,
      validation_summary: results.validation_summary
    }

    format = results.config.output_format

    case format do
      "json" ->
        json_report = Jason.encode!(report_data, pretty: true)
        report_file = "doctrine_compliance_report_#{DateTime.to_unix(report_data.timestamp)}.json"
        File.write!(report_file, json_report)
        Mix.shell().info("📄 JSON compliance report saved: #{report_file}")

      _ ->
        Mix.shell().info("📊 Doctrine Compliance Report:")
        display_compliance_summary(report_data)
    end
  end

  defp display_compliance_summary(report_data) do
    Mix.shell().info("  Timestamp: #{report_data.timestamp}")
    Mix.shell().info("  Overall Compliance: #{format_percent(report_data.overall_compliance)}")
    Mix.shell().info("  Status: #{report_data.validation_summary.overall_status}")

    Mix.shell().info("\n  Pillar Results:")

    Enum.each(report_data.pillar_results, fn {pillar, result} ->
      print_pillar_detail(pillar, result, "    ")
    end)
  end

  # Output vocabulary. The distinction this whole task turns on is between
  # "✅ checked and clean" and "❓ never checked" - they must never render alike.
  defp status_icon(:compliant), do: "✅"
  defp status_icon(:violations), do: "⚠️"
  defp status_icon(:major_violations), do: "⚠️"
  defp status_icon(:critical_violations), do: "❌"
  defp status_icon(:error), do: "❌"
  defp status_icon(:not_implemented), do: "❓"
  defp status_icon(:partial), do: "❓"

  defp format_percent(nil), do: "not measured"
  defp format_percent(score), do: "#{score}%"

  defp print_pillar_detail(pillar, result, indent) do
    label =
      case result.status do
        :not_implemented -> "NOT IMPLEMENTED - no detector ran"
        :partial -> "PARTIAL - #{result.detectors_run}/#{result.detectors_total} detectors ran"
        _ -> format_percent(result.compliance_score)
      end

    Mix.shell().info("#{indent}#{status_icon(result.status)} #{pillar}: #{label}")

    Enum.each(result[:violations] || [], fn violation ->
      Mix.shell().info("#{indent}   • #{violation}")
    end)

    Enum.each(result[:unchecked] || [], fn %{detector: detector, replacement: replacement} ->
      hint =
        if replacement, do: " → enforced by: #{replacement}", else: " → not enforced anywhere"

      Mix.shell().info("#{indent}   ? not checked: #{detector}#{hint}")
    end)
  end

  defp display_results(results, opts) do
    if results[:status] != :dry_run_completed do
      Map.get(results, :config, %{})
      |> Map.get(:output_format, "table")
      |> case do
        "json" ->
          display_json_results(results)

        _ ->
          display_table_results(results, opts)
      end
    end
  end

  defp display_table_results(results, opts) do
    print_section("Doctrine Compliance Results", opts)

    if Map.has_key?(results, :overall_compliance) do
      overall_status = results.validation_summary.overall_status

      Mix.shell().info("📊 Overall Compliance: #{format_percent(results.overall_compliance)}")
      Mix.shell().info("📋 Status: #{status_icon(overall_status)} #{overall_status}")
      Mix.shell().info("⏱️  Duration: #{results.validation_duration_ms}ms")

      Mix.shell().info(
        "🏛️  Pillars: #{results.compliant_pillars}/#{results.total_pillars} fully checked and clean"
      )

      if results.critical_violations > 0 do
        Mix.shell().info("🚨 Critical Violations: #{results.critical_violations}")
      end

      if results.major_violations > 0 do
        Mix.shell().info("⚠️  Major Violations: #{results.major_violations}")
      end

      if results.unchecked_detectors > 0 do
        Mix.shell().info("❓ Unimplemented detectors: #{results.unchecked_detectors}")

        Mix.shell().info(
          "   This run did NOT establish compliance. Use `mix check.doctrines` for enforced pillars."
        )
      end

      # Show pillar details
      if opts[:verbose] do
        Mix.shell().info("\n📋 Pillar Details:")

        Enum.each(results.pillar_results, fn {pillar, result} ->
          print_pillar_detail(pillar, result, "  ")
        end)
      end
    else
      # Single pillar result
      Mix.shell().info("📊 Pillar Compliance: #{format_percent(results.compliance_score)}")
      Mix.shell().info("📋 Status: #{status_icon(results.status)} #{results.status}")

      Enum.each(results[:unchecked] || [], fn %{detector: detector, replacement: replacement} ->
        hint =
          if replacement, do: " → enforced by: #{replacement}", else: " → not enforced anywhere"

        Mix.shell().info("  ? not checked: #{detector}#{hint}")
      end)

      if results[:violations] && results.violations != [] do
        Mix.shell().info("\n⚠️  Violations:")

        Enum.each(results.violations, fn violation ->
          Mix.shell().info("  • #{violation}")
        end)
      end
    end
  end

  defp display_json_results(results) do
    json_output = Jason.encode!(results, pretty: true)
    Mix.shell().info(json_output)
  end

  defp determine_exit_code(results, opts) do
    System.halt(exit_code(results, opts))
  end

  @doc """
  Exit code for a completed validation run.

  Separated from `System.halt/1` so the decision can be tested; `run/1` halts
  with whatever this returns.

  The governing rule is that code 0 is a positive claim - "every detector in
  scope ran and found nothing" - and an unimplemented detector can never
  support it. Incomplete runs get code 4.
  """
  @spec exit_code(map(), keyword()) :: 0 | 1 | 2 | 3 | 4
  def exit_code(results, opts) do
    cond do
      results[:status] == :dry_run_completed ->
        0

      # Critical violations = session termination level
      Map.get(results, :critical_violations, 0) > 0 ->
        2

      # Major violations in strict mode = failure.
      # `opts[:strict]` is `nil` when the flag is absent, and `nil and _` raises
      # BadBooleanError - which it did, on every non-strict run, after the
      # results had already been printed.
      opts[:strict] == true and Map.get(results, :major_violations, 0) > 0 ->
        1

      # Individual pillar failure = failure
      Map.get(results, :status, :compliant) == :error ->
        1

      # Anything unchecked means compliance was not established. This is
      # deliberately evaluated before the compliance-threshold branch: an
      # incomplete run must not fall through to a success code.
      unchecked_count(results) > 0 ->
        4

      # Overall compliance below threshold = failure
      compliance_below_threshold?(results) ->
        1

      true ->
        0
    end
  end

  defp unchecked_count(results) do
    Map.get(results, :unchecked_detectors) || length(Map.get(results, :unchecked, []))
  end

  defp compliance_below_threshold?(results) do
    case Map.get(results, :overall_compliance, 100) do
      nil -> true
      score -> score < 95
    end
  end

  # Helper functions for output formatting

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp print_header(title, opts) do
    if opts[:format] != "json" do
      Mix.shell().info("\n" <> IO.ANSI.bright() <> "=== #{title} ===" <> IO.ANSI.reset())
    end
  end

  defp print_section(title, opts) do
    if opts[:format] != "json" do
      Mix.shell().info("\n" <> IO.ANSI.yellow() <> "#{title}:" <> IO.ANSI.reset())
    end
  end
end
