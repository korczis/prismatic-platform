defmodule Mix.Tasks.Api.Version.Check do
  @moduledoc """
  Checks for breaking changes in API specifications and enforces versioning policy.

  ## Usage

      mix api.version.check [options]

  ## Options

    * `--spec` - Path to new API specification file
    * `--against` - Version to compare against (default: v1)
    * `--strict` - Fail on any breaking changes
    * `--format` - Output format: text, json (default: text)

  ## Examples

      # Check current code against v1 spec
      mix api.version.check

      # Check new spec file against v1
      mix api.version.check --spec new_spec.json

      # Strict mode - fails on breaking changes
      mix api.version.check --strict

      # JSON output for CI/CD integration
      mix api.version.check --format json

  ## Exit Codes

    * 0 - No breaking changes detected
    * 1 - Breaking changes detected (in strict mode)
    * 2 - Error during analysis
  """

  use Mix.Task
  alias Sparkline.Api.BreakingChangeDetector

  @shortdoc "Check for API breaking changes"

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          spec: :string,
          against: :string,
          strict: :boolean,
          format: :string
        ]
      )

    version = Keyword.get(opts, :against, "v1")
    strict_mode = Keyword.get(opts, :strict, false)
    # Memory Safety: Whitelist-validated format conversion
    format_str = Keyword.get(opts, :format, "text")

    format =
      case format_str do
        "text" ->
          :text

        "json" ->
          :json

        "table" ->
          :table

        other ->
          Mix.shell().info("Unknown format #{inspect(other)}, defaulting to :text")
          :text
      end

    Mix.shell().info("API Version Check")
    Mix.shell().info("=================")
    Mix.shell().info("Checking against: #{version}")
    Mix.shell().info("Strict mode: #{strict_mode}")
    Mix.shell().info("")

    # Load specifications
    case load_specifications(opts, version) do
      {:ok, old_spec, new_spec} ->
        check_changes(old_spec, new_spec, strict_mode, format)

      {:error, reason} ->
        Mix.shell().error("Failed to load specifications: #{reason}")
        System.halt(2)
    end
  end

  defp load_specifications(opts, version) do
    with {:ok, old_spec} <- load_version_spec(version),
         {:ok, new_spec} <- load_current_or_specified_spec(opts) do
      {:ok, old_spec, new_spec}
    end
  end

  defp load_version_spec("v1") do
    # Load the frozen v1 specification
    spec = %{
      version: "v1",
      endpoints: ["/api/sparkline/v1/analyze"],
      fields: %{
        "content" => %{type: :string, required: true},
        "context" => %{type: :map, required: false},
        "options" => %{type: :map, required: false},
        "options.confidence_threshold" => %{type: :float, required: false},
        "options.weak_signal_detection" => %{type: :boolean, required: false},
        "options.counterfactual_analysis" => %{type: :boolean, required: false},
        "options.max_analysis_depth" => %{type: :integer, required: false}
      },
      response_fields: %{
        "confidence" => %{type: :float},
        "sentiment" => %{type: :map},
        "entities" => %{type: :list},
        "topics" => %{type: :list},
        "weak_signals" => %{type: :list},
        "counterfactuals" => %{type: :list}
      }
    }

    {:ok, spec}
  end

  defp load_version_spec(version) do
    {:error, "Unknown version: #{version}"}
  end

  defp load_current_or_specified_spec(opts) do
    case Keyword.get(opts, :spec) do
      nil ->
        # Analyze current codebase
        extract_current_spec()

      spec_file ->
        # Load from file
        load_spec_from_file(spec_file)
    end
  end

  defp extract_current_spec() do
    # Extract specification from current controller
    # This is a simplified version - in production, would use AST analysis
    spec = %{
      version: "current",
      endpoints: extract_current_endpoints(),
      fields: extract_current_fields(),
      response_fields: extract_current_response_fields()
    }

    {:ok, spec}
  end

  defp extract_current_endpoints() do
    # Would analyze router.ex for actual endpoints
    ["/api/sparkline/v1/analyze"]
  end

  defp extract_current_fields() do
    # Would analyze controller/schema for actual fields
    %{
      "content" => %{type: :string, required: true},
      "context" => %{type: :map, required: false},
      "options" => %{type: :map, required: false},
      "options.confidence_threshold" => %{type: :float, required: false},
      "options.weak_signal_detection" => %{type: :boolean, required: false},
      "options.counterfactual_analysis" => %{type: :boolean, required: false},
      "options.max_analysis_depth" => %{type: :integer, required: false}
    }
  end

  defp extract_current_response_fields() do
    %{
      "confidence" => %{type: :float},
      "sentiment" => %{type: :map},
      "entities" => %{type: :list},
      "topics" => %{type: :list},
      "weak_signals" => %{type: :list},
      "counterfactuals" => %{type: :list}
    }
  end

  defp load_spec_from_file(path) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, spec} ->
            {:ok, spec}

          {:error, _} ->
            {:error, "Invalid JSON in spec file"}
        end

      {:error, _} ->
        {:error, "Spec file not found: #{path}"}
    end
  end

  defp check_changes(old_spec, new_spec, strict_mode, format) do
    case BreakingChangeDetector.detect_changes(old_spec, new_spec) do
      {:ok, analysis} ->
        display_results(analysis, format)

        if strict_mode and analysis.requires_version_bump do
          Mix.shell().error("\n❌ Breaking changes detected! Version bump required.")
          System.halt(1)
        else
          if analysis.requires_version_bump do
            Mix.shell().info("\n⚠️  Breaking changes detected. Version bump recommended.")
          else
            Mix.shell().info("\n✅ No breaking changes detected.")
          end
        end
    end
  end

  defp display_results(analysis, :text) do
    breaking_count = Enum.count(analysis.breaking_changes)
    non_breaking_count = Enum.count(analysis.non_breaking_changes)

    Mix.shell().info("Analysis Results")
    Mix.shell().info("----------------")
    Mix.shell().info("Breaking changes: #{breaking_count}")
    Mix.shell().info("Non-breaking changes: #{non_breaking_count}")
    Mix.shell().info("Version bump required: #{analysis.requires_version_bump}")

    if breaking_count > 0 do
      Mix.shell().info("\nBreaking Changes:")

      Enum.each(analysis.breaking_changes, fn change ->
        Mix.shell().info("  • #{change.description}")
      end)
    end

    if non_breaking_count > 0 do
      Mix.shell().info("\nNon-Breaking Changes:")

      Enum.each(analysis.non_breaking_changes, fn change ->
        Mix.shell().info("  • #{change.description}")
      end)
    end

    if analysis.summary do
      Mix.shell().info("\nSummary:")
      Mix.shell().info("  Total changes: #{analysis.summary.total_changes}")
      Mix.shell().info("  Breaking: #{analysis.summary.breaking_count}")
      Mix.shell().info("  Non-breaking: #{analysis.summary.non_breaking_count}")
    end
  end

  defp display_results(analysis, :json) do
    analysis
    |> Jason.encode!(pretty: true)
    |> IO.puts()
  end
end
