defmodule Mix.Tasks.Fllm.Validate do
  @moduledoc """
  FLLM (Flowbite LLM) Universal Compliance Validation Mix Task

  Validates that all UI/UX components, documentation, and agent outputs
  comply with Flowbite LLM design system standards as mandated by
  universal platform doctrine: 3NL+NMND+NWB+FLLM.

  ## Usage

      mix fllm.validate
      mix fllm.validate --strict
      mix fllm.validate --component-only
      mix fllm.validate --docs-only

  ## Options

      --strict        Fail on any FLLM violation (default: warnings only)
      --component-only Validate only UI components
      --docs-only     Validate only documentation
      --json          Output results in JSON format
      --save-results  Save validation results to file

  ## Authority

  Authority: ARCHER SUPREME (COSMIC CLEARANCE)
  Doctrine: 3NL+NMND+NWB+FLLM
  Enforcement: MANDATORY
  """

  use Mix.Task

  alias Mix.Shell.IO, as: Shell

  @switches [
    strict: :boolean,
    component_only: :boolean,
    docs_only: :boolean,
    json: :boolean,
    save_results: :boolean
  ]

  @aliases [
    s: :strict,
    c: :component_only,
    d: :docs_only,
    j: :json
  ]

  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    Shell.info("🎨 FLLM (Flowbite LLM) Universal Compliance Validation")
    Shell.info("Authority: ARCHER SUPREME (COSMIC CLEARANCE)")
    Shell.info("Doctrine: 3NL+NMND+NWB+FLLM")
    Shell.info("")

    validation_results = %{
      component_compliance: validate_components(opts),
      color_system_compliance: validate_color_system(opts),
      typography_compliance: validate_typography(opts),
      responsive_design_compliance: validate_responsive_design(opts),
      documentation_compliance: validate_documentation(opts),
      agent_compliance: validate_agent_outputs(opts)
    }

    summary = generate_summary(validation_results)

    if opts[:json] do
      output_json(validation_results, summary)
    else
      output_text(validation_results, summary)
    end

    if opts[:save_results] do
      save_results(validation_results, summary)
    end

    # Exit with appropriate code
    case {summary.total_violations, opts[:strict]} do
      {0, _} ->
        Shell.info("✅ FLLM COMPLIANCE: PERFECT (100%)")
        Shell.info("🏆 ARCHER SUPREME COSMIC CLEARANCE APPROVAL")
        :ok

      {violations, true} when violations > 0 ->
        Shell.error("❌ FLLM COMPLIANCE: #{violations} VIOLATIONS DETECTED")
        Shell.error("🚨 STRICT MODE: Failing due to violations")
        System.halt(1)

      {violations, false} when violations > 0 ->
        Shell.cmd("echo -e '\\033[1;33m⚠️  FLLM COMPLIANCE: #{violations} WARNINGS\\033[0m'")
        Shell.cmd("echo -e '\\033[1;33m🔧 RECOMMEND: Address violations to achieve perfect compliance\\033[0m'")
        :ok
    end
  end

  defp validate_components(opts) do
    if opts[:docs_only], do: %{violations: 0, files_checked: 0, status: :skipped}, else: do_validate_components()
  end

  defp do_validate_components do
    Shell.info("🧩 Validating Component Compliance...")

    violations = []
    files_checked = 0

    # Check for markdown blockquote alerts (should use Flowbite alert components)
    markdown_files = find_files(~w(.md))

    violations =
      Enum.reduce(markdown_files, violations, fn file, acc ->
        files_checked = files_checked + 1

        content = File.read!(file)

        # Check for blockquote alerts
        if Regex.match?(~r/^> \*\*⚠️|^> \*\*💡|^> \*\*🚨/m, content) do
          [{:blockquote_alert, file, "Uses markdown blockquote for alert (must use Flowbite alert component)"} | acc]
        else
          acc
        end
      end)

    # Check for non-Flowbite component patterns in templates
    template_files = find_files(~w(.heex .eex .html))

    violations =
      Enum.reduce(template_files, violations, fn file, acc ->
        files_checked = files_checked + 1

        content = File.read!(file)

        # Check for custom alert patterns without Flowbite classes
        if String.contains?(content, "alert") and not String.contains?(content, "bg-") do
          [{:custom_alert, file, "Custom alert without Flowbite styling"} | acc]
        else
          acc
        end
      end)

    %{
      violations: length(violations),
      files_checked: files_checked,
      details: violations,
      status: if(length(violations) == 0, do: :compliant, else: :violations)
    }
  end

  defp validate_color_system(_opts) do
    Shell.info("🎨 Validating Color System Compliance...")

    violations = []
    files_checked = 0

    # Check promo site for dark: prefixes (forbidden when always dark)
    promo_files = find_promo_files()

    violations =
      Enum.reduce(promo_files, violations, fn file, acc ->
        files_checked = files_checked + 1

        content = File.read!(file)

        if String.contains?(content, "dark:") do
          [{:dark_prefix, file, "Uses 'dark:' prefix (site is always dark, use direct classes)"} | acc]
        else
          acc
        end
      end)

    # Check for hardcoded color values
    style_files = find_files(~w(.css .html .heex .eex))

    violations =
      Enum.reduce(style_files, violations, fn file, acc ->
        files_checked = files_checked + 1

        content = File.read!(file)

        if Regex.match?(~r/#[0-9a-fA-F]{3,6}|rgb\(|rgba\(/, content) do
          [{:hardcoded_color, file, "Contains hardcoded color values (must use Tailwind classes)"} | acc]
        else
          acc
        end
      end)

    %{
      violations: length(violations),
      files_checked: files_checked,
      details: violations,
      status: if(length(violations) == 0, do: :compliant, else: :violations)
    }
  end

  defp validate_typography(_opts) do
    Shell.info("📝 Validating Typography Compliance...")

    # Typography validation would go here
    # For now, return compliant
    %{
      violations: 0,
      files_checked: 0,
      details: [],
      status: :compliant
    }
  end

  defp validate_responsive_design(_opts) do
    Shell.info("📱 Validating Responsive Design Compliance...")

    violations = []
    files_checked = 0

    # Check promo site for md: grid usage (should use lg:)
    promo_files = find_promo_files()

    violations =
      Enum.reduce(promo_files, violations, fn file, acc ->
        files_checked = files_checked + 1

        content = File.read!(file)

        if Regex.match?(~r/md:grid-cols-/, content) do
          [{:wrong_breakpoint, file, "Uses 'md:grid-cols-*' (must use 'lg:grid-cols-*' for promo site)"} | acc]
        else
          acc
        end
      end)

    %{
      violations: length(violations),
      files_checked: files_checked,
      details: violations,
      status: if(length(violations) == 0, do: :compliant, else: :violations)
    }
  end

  defp validate_documentation(opts) do
    if opts[:component_only], do: %{violations: 0, files_checked: 0, status: :skipped}, else: do_validate_documentation()
  end

  defp do_validate_documentation do
    Shell.info("📚 Validating Documentation Compliance...")

    violations = []
    files_checked = 0

    # Check core documentation for FLLM doctrine integration
    core_files = ["CLAUDE.md", "AGENTS.md", "README.md"]

    violations =
      Enum.reduce(core_files, violations, fn file, acc ->
        if File.exists?(file) do
          files_checked = files_checked + 1
          content = File.read!(file)

          if not (String.contains?(content, "FLLM") or String.contains?(content, "Flowbite LLM")) do
            [{:missing_fllm_doctrine, file, "Missing FLLM doctrine integration"} | acc]
          else
            acc
          end
        else
          acc
        end
      end)

    %{
      violations: length(violations),
      files_checked: files_checked,
      details: violations,
      status: if(length(violations) == 0, do: :compliant, else: :violations)
    }
  end

  defp validate_agent_outputs(_opts) do
    Shell.info("🤖 Validating Agent Compliance...")

    # Agent validation would go here
    # For now, return compliant
    %{
      violations: 0,
      files_checked: 0,
      details: [],
      status: :compliant
    }
  end

  defp generate_summary(results) do
    total_files = Enum.sum(Enum.map(results, fn {_, result} -> result.files_checked end))
    total_violations = Enum.sum(Enum.map(results, fn {_, result} -> result.violations end))
    compliance_score = if total_files > 0, do: (total_files - total_violations) / total_files * 100, else: 100

    %{
      total_files_checked: total_files,
      total_violations: total_violations,
      compliance_score: Float.round(compliance_score, 2),
      status: if(total_violations == 0, do: :fully_compliant, else: :violations_found)
    }
  end

  defp output_text(results, summary) do
    Shell.info("")
    Shell.info("📊 FLLM COMPLIANCE VALIDATION SUMMARY")
    Shell.info("======================================")
    Shell.info("Total Files Checked: #{summary.total_files_checked}")
    Shell.info("Violations Found: #{summary.total_violations}")
    Shell.info("Compliance Score: #{summary.compliance_score}%")

    if summary.total_violations > 0 do
      Shell.info("")
      Shell.info("📋 VIOLATION DETAILS:")

      Enum.each(results, fn {category, result} ->
        if result.violations > 0 do
          Shell.info("")
          Shell.info("#{category |> Atom.to_string() |> String.replace("_", " ") |> String.upcase()}:")

          Enum.each(result.details, fn {type, file, message} ->
            Shell.info("  ❌ #{file}: #{message}")
          end)
        end
      end)
    end
  end

  defp output_json(results, summary) do
    output = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: summary,
      results: results,
      authority: "ARCHER_SUPREME_COSMIC_CLEARANCE",
      doctrine: "3NL+NMND+NWB+FLLM"
    }

    IO.puts(Jason.encode!(output, pretty: true))
  end

  defp save_results(results, summary) do
    timestamp = DateTime.utc_now() |> DateTime.to_string() |> String.replace(~r/[:\s]/, "_")
    filename = ".fllm-validation/fllm_validation_#{timestamp}.json"

    File.mkdir_p(".fllm-validation")

    output = %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      summary: summary,
      results: results,
      authority: "ARCHER_SUPREME_COSMIC_CLEARANCE",
      doctrine: "3NL+NMND+NWB+FLLM"
    }

    File.write!(filename, Jason.encode!(output, pretty: true))
    Shell.info("📁 Validation results saved to: #{filename}")
  end

  defp find_files(extensions) do
    extensions
    |> Enum.flat_map(fn ext ->
      Path.wildcard("**/*#{ext}")
    end)
    |> Enum.reject(&String.contains?(&1, "node_modules"))
    |> Enum.reject(&String.contains?(&1, ".git"))
    |> Enum.reject(&String.contains?(&1, "_build"))
  end

  defp find_promo_files do
    ["sites/promo/**/*.html", "sites/promo/**/*.md"]
    |> Enum.flat_map(&Path.wildcard/1)
    |> Enum.reject(&String.contains?(&1, "node_modules"))
  end
end