defmodule Mix.Tasks.Doc.Update do
  @moduledoc """
  Update documentation with dynamic content.

  Eliminates hardcoded values in CLAUDE.md and other documentation files
  by replacing them with real-time platform statistics.

  ## Usage

      mix doc.update                    # Update all documentation
      mix doc.update --validate         # Validate claims only
      mix doc.update --variables        # Show dynamic variables

  ## Examples

      # Update CLAUDE.md with current platform statistics
      mix doc.update

      # Validate all claims against actual platform state
      mix doc.update --validate

      # Show all available dynamic variables
      mix doc.update --variables

  ## NCLB/NMND/NWB Compliance
  - Zero hardcoded statistics in documentation
  - Evidence-based claims only
  - Real-time synchronization with platform state
  """

  use Mix.Task
  require Logger

  @shortdoc "Update documentation with dynamic content"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start", [])

    {opts, _args, _invalid} = OptionParser.parse(args,
      switches: [
        validate: :boolean,
        variables: :boolean,
        verbose: :boolean
      ],
      aliases: [
        v: :validate,
        s: :variables
      ]
    )

    cond do
      opts[:validate] ->
        validate_claims(opts)

      opts[:variables] ->
        show_variables(opts)

      true ->
        update_documentation(opts)
    end
  end

  defp update_documentation(opts) do
    Mix.shell().info("🔄 Updating documentation with dynamic content...")

    case Prismatic.DocumentationEngine.update_claude_md() do
      {:ok, :updated} ->
        Mix.shell().info("✅ CLAUDE.md updated successfully")

        if opts[:verbose] do
          show_summary()
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to update documentation: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp validate_claims(opts) do
    Mix.shell().info("📊 Validating documentation claims against platform state...")

    case Prismatic.DocumentationEngine.validate_claims() do
      {:ok, results} ->
        evidence_ratio = results.evidence_ratio
        claims_count = length(results.claims)
        accurate_count = Enum.count(results.validation_results, & &1.is_accurate)

        Mix.shell().info("✅ Claims validation complete")
        Mix.shell().info("   📈 Evidence ratio: #{Float.round(evidence_ratio * 100, 1)}%")
        Mix.shell().info("   📊 Accurate claims: #{accurate_count}/#{claims_count}")

        if opts[:verbose] do
          show_detailed_validation(results.validation_results)
        end

        if evidence_ratio < 0.8 do
          Mix.shell().error("⚠️  Evidence ratio below 80% threshold")
          System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to validate claims: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_variables(opts) do
    Mix.shell().info("📋 Available dynamic variables:")

    case Prismatic.DocumentationEngine.get_dynamic_variables() do
      {:ok, variables} ->
        Enum.each(variables, fn {key, value} ->
          Mix.shell().info("   #{key}: #{value}")
        end)

        Mix.shell().info("")
        Mix.shell().info("✅ #{map_size(variables)} dynamic variables available")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to get variables: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp show_summary do
    case Prismatic.DocumentationEngine.get_dynamic_variables() do
      {:ok, variables} ->
        Mix.shell().info("")
        Mix.shell().info("📊 Updated with current platform statistics:")
        Mix.shell().info("   Apps: #{variables["app_count"]} (#{variables["prismatic_app_count"]} Prismatic)")
        Mix.shell().info("   LOC: #{variables["loc_count"]}")
        Mix.shell().info("   Agents: #{variables["agent_count"]} (#{variables["aiad_agent_count"]} AIAD, #{variables["claude_agent_count"]} Claude)")
        Mix.shell().info("   Commands: #{variables["command_count"]}")
        Mix.shell().info("   Quality: #{variables["quality_score"]}")
        Mix.shell().info("   Generation: #{variables["generation"]}")
        Mix.shell().info("   OSINT Tools: #{variables["osint_tool_count"]}")

      {:error, _} ->
        Mix.shell().info("   (Statistics unavailable)")
    end
  end

  defp show_detailed_validation(validation_results) do
    Mix.shell().info("")
    Mix.shell().info("📋 Detailed validation results:")

    Enum.each(validation_results, fn result ->
      status = if result.is_accurate, do: "✅", else: "❌"
      Mix.shell().info("   #{status} #{result.claim.type}: #{result.claim.claimed_value} → #{result.actual_value}")

      if not result.is_accurate do
        Mix.shell().info("      Context: #{result.claim.line_context}")
      end
    end)
  end
end
