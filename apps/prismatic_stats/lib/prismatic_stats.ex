# TACH:EXEMPT - Statistics update only
# KNOW:ACADEMY_OK - Existing app, Academy topic pre-dates this change
defmodule PrismaticStats do
  @moduledoc """
  Dynamic Platform Statistics Engine.

  Eliminates all hardcoded platform statistics through real-time data collection
  and automated documentation generation. Follows NMND/NWB principles for
  permanent accuracy and zero manual updates.

  ## Features

  - **Real-Time Statistics**: Live calculation of all platform metrics
  - **Self-Registering Providers**: Automatic discovery and integration
  - **ETS-Based Registry**: Sub-millisecond access to statistics
  - **Dynamic Documentation**: Auto-generated docs from live data
  - **File System Monitoring**: Automatic cache invalidation on changes
  - **Validation Framework**: Continuous consistency checking

  ## Usage

      # Get all current statistics
      stats = PrismaticStats.get_all_statistics()

      # Get specific category
      agent_stats = PrismaticStats.get_statistics(:agents)

      # Update documentation with current data
      PrismaticStats.update_documentation()

      # Validate statistics consistency
      {:ok, results} = PrismaticStats.validate()

  ## NMND/NWB Compliance

  - **NO MERCY, NO DOUBTS**: Zero tolerance for hardcoded statistics
  - **NO WAY BACK**: Permanent automation, no manual fallbacks
  - **REAL-TIME ACCURACY**: Documentation always reflects current reality

  ## Architecture

  The system follows a modular provider architecture:

  1. **Registry** (`PrismaticStats.Registry`): Central ETS-based storage
  2. **Providers** (`PrismaticStats.Providers.*`): Self-registering data sources
  3. **FileWatcher** (`PrismaticStats.FileWatcher`): Real-time change detection
  4. **Validator** (`PrismaticStats.Validator`): Consistency enforcement
  5. **Mix Tasks** (`Mix.Tasks.Stats.*`): CLI integration
  """

  @doc """
  Get all current platform statistics.

  Returns a comprehensive map with real-time platform metrics.

  ## Example

      iex> stats = PrismaticStats.get_all_statistics()
      iex> stats["agents"]["aiad_agents_total"]
      1085
  """
  defdelegate get_all_statistics(), to: PrismaticStats.Registry

  @doc """
  Get statistics for a specific category.

  ## Example

      iex> agent_stats = PrismaticStats.get_statistics(:agents)
      iex> agent_stats["aiad_agents_total"]
      1085
  """
  defdelegate get_statistics(category), to: PrismaticStats.Registry

  @doc """
  Get formatted statistics for documentation templates.

  Returns statistics in a format suitable for EEx template rendering.

  ## Example

      iex> formatted = PrismaticStats.get_formatted_statistics()
      iex> formatted["aiad_agents_total"]
      1085
  """
  defdelegate get_formatted_statistics(), to: PrismaticStats.Registry

  @doc """
  Force refresh of all statistics.

  Invalidates cache and recalculates all metrics from providers.
  """
  defdelegate invalidate_cache(), to: PrismaticStats.Registry

  @doc """
  Validate all statistics for consistency.

  Returns validation results indicating any issues found.

  ## Example

      iex> {:ok, results} = PrismaticStats.validate()
      iex> results.agent_consistency
      {:ok, "Agent counts consistent: 1085 total"}
  """
  defdelegate validate(), to: PrismaticStats.Validator, as: :validate_statistics

  @doc """
  Get validation summary.

  Returns a summary of the last validation run.

  ## Example

      iex> summary = PrismaticStats.get_validation_summary()
      iex> summary.status
      :healthy
  """
  defdelegate get_validation_summary(), to: PrismaticStats.Validator

  @doc """
  Update platform documentation with current statistics.

  Regenerates CLAUDE.md and AGENTS.md using dynamic data.
  """
  def update_documentation(opts \\ []) do
    # Run the Mix task programmatically
    Mix.Task.run("stats.update_docs", format_mix_args(opts))
  end

  @doc """
  Get current status of the statistics engine.

  Returns health information about all components.

  ## Example

      iex> status = PrismaticStats.get_status()
      iex> status.registry_active
      true
  """
  def get_status do
    %{
      registry_active: Process.whereis(PrismaticStats.Registry) != nil,
      file_watcher_active: Process.whereis(PrismaticStats.FileWatcher) != nil,
      validator_active: Process.whereis(PrismaticStats.Validator) != nil,
      statistics_available: get_all_statistics() != %{},
      last_validation: get_validation_summary()
    }
  end

  ## Private Functions

  defp format_mix_args(opts) do
    Enum.reduce(opts, [], fn
      {:dry_run, true}, acc -> ["--dry-run" | acc]
      {:force, true}, acc -> ["--force" | acc]
      {:verbose, true}, acc -> ["--verbose" | acc]
      {:files, files}, acc when is_list(files) ->
        ["--files", Enum.join(files, ",") | acc]
      {:files, file}, acc when is_binary(file) ->
        ["--files", file | acc]
      _, acc -> acc
    end)
    |> Enum.reverse()
  end

  ## Helper Functions for Templates

  @doc """
  Format a LOC (Lines of Code) count for display.

  ## Examples

      iex> PrismaticStats.format_loc(928238)
      "928K"

      iex> PrismaticStats.format_loc(1500000)
      "1.5M"
  """
  def format_loc(count) when is_integer(count) do
    cond do
      count >= 1_000_000 -> "#{Float.round(count / 1_000_000, 1)}M"
      count >= 1_000 -> "#{Float.round(count / 1_000, 0)}K"
      true -> to_string(count)
    end
  end

  @doc """
  Format a timestamp for display.

  ## Example

      iex> PrismaticStats.format_timestamp(1709380800000)
      "2024-03-02 12:00:00 UTC"
  """
  def format_timestamp(timestamp_ms) when is_integer(timestamp_ms) do
    timestamp_ms
    |> DateTime.from_unix!(:millisecond)
    |> DateTime.to_string()
  end

  @doc """
  Get platform version from VERSION file.

  ## Example

      iex> PrismaticStats.get_platform_version()
      "11.2.0"
  """
  def get_platform_version do
    case File.read("VERSION") do
      {:ok, version} -> String.trim(version)
      _ -> "Unknown"
    end
  end
end