defmodule PrismaticApi.AI.ChangelogGenerator do
  @moduledoc """
  AI-powered changelog generator from API code diffs.

  Analyzes git history and code changes to automatically generate
  human-readable changelog entries for API versions.

  ## Features

  - **Diff Analysis**: Parses git diffs for API-relevant changes
  - **Breaking Change Detection**: Identifies backwards-incompatible changes
  - **Semantic Categorization**: Groups changes by type (added, changed, deprecated, removed)
  - **Migration Guide Generation**: Creates upgrade paths for breaking changes
  - **Version Comparison**: Compares arbitrary API versions

  ## Changelog Format

  Follows Keep a Changelog (https://keepachangelog.com/) conventions:
  - Added: New features
  - Changed: Changes to existing functionality
  - Deprecated: Features marked for removal
  - Removed: Removed features
  - Fixed: Bug fixes
  - Security: Security-related changes
  """

  alias PrismaticApi.Discovery.Registry

  @type change_type :: :added | :changed | :deprecated | :removed | :fixed | :security
  @type breaking_level :: :none | :minor | :major

  @type changelog_entry :: %{
          type: change_type(),
          summary: String.t(),
          details: String.t() | nil,
          endpoint: String.t() | nil,
          breaking: breaking_level(),
          migration: String.t() | nil
        }

  @type changelog :: %{
          version: String.t(),
          date: Date.t(),
          entries: [changelog_entry()],
          breaking_changes: [changelog_entry()],
          summary: String.t()
        }

  # Public API

  @doc """
  Generates a changelog for the current API version based on recent changes.
  """
  @spec generate_current() :: changelog()
  def generate_current do
    version = PrismaticApi.Spec.ApiSpec.version()
    entries = analyze_recent_changes()
    breaking = Enum.filter(entries, &(&1.breaking != :none))

    %{
      version: version,
      date: Date.utc_today(),
      entries: entries,
      breaking_changes: breaking,
      summary: generate_summary(entries)
    }
  end

  @doc """
  Generates a changelog comparing two API versions or commit refs.
  """
  @spec generate_diff(String.t(), String.t()) :: changelog()
  def generate_diff(from_ref, to_ref) do
    entries = analyze_diff(from_ref, to_ref)
    breaking = Enum.filter(entries, &(&1.breaking != :none))

    %{
      version: "#{from_ref}...#{to_ref}",
      date: Date.utc_today(),
      entries: entries,
      breaking_changes: breaking,
      summary: generate_summary(entries)
    }
  end

  @doc """
  Analyzes current endpoints against a baseline to detect changes.
  """
  @spec analyze_against_baseline(map()) :: [changelog_entry()]
  def analyze_against_baseline(baseline_endpoints) do
    current = Registry.all_endpoints() |> endpoints_to_map()
    baseline = normalize_baseline(baseline_endpoints)

    added = detect_added(current, baseline)
    removed = detect_removed(current, baseline)
    changed = detect_changed(current, baseline)

    added ++ removed ++ changed
  end

  @doc """
  Exports changelog to various formats.
  """
  @spec export(changelog(), :markdown | :json | :html) :: String.t()
  def export(changelog, format \\ :markdown)

  def export(changelog, :markdown) do
    """
    # Changelog

    ## [#{changelog.version}] - #{changelog.date}

    #{changelog.summary}

    #{format_entries_markdown(changelog.entries)}

    #{format_breaking_changes_markdown(changelog.breaking_changes)}
    """
  end

  def export(changelog, :json) do
    Jason.encode!(changelog, pretty: true)
  end

  def export(changelog, :html) do
    markdown = export(changelog, :markdown)
    markdown_to_html(markdown)
  end

  @doc """
  Generates a migration guide for breaking changes.
  """
  @spec generate_migration_guide(changelog()) :: String.t()
  def generate_migration_guide(%{breaking_changes: []}), do: "No migration required."

  def generate_migration_guide(%{breaking_changes: changes, version: version}) do
    """
    # Migration Guide for #{version}

    This version contains #{length(changes)} breaking change(s) that require attention.

    ## Breaking Changes Overview

    #{Enum.map_join(changes, "\n\n", &format_breaking_change/1)}

    ## Step-by-Step Migration

    #{generate_migration_steps(changes)}

    ## Testing Your Migration

    After making the above changes, verify your integration:

    1. Run your test suite against the new API version
    2. Check that all API calls return expected responses
    3. Verify error handling for deprecated patterns
    4. Monitor logs for deprecation warnings

    ## Support

    If you encounter issues during migration, please:
    - Check the API documentation at /api/swaggerui
    - Review the full changelog for context
    - Contact support with your specific use case
    """
  end

  # Private Functions - Change Analysis

  defp analyze_recent_changes do
    # In production, would use git log to detect recent changes
    # For now, analyze current state against assumed baseline
    current_endpoints = Registry.all_endpoints()

    current_endpoints
    |> Enum.map(&endpoint_to_entry/1)
  end

  defp endpoint_to_entry(endpoint) do
    %{
      type: :added,
      summary:
        "Endpoint `#{endpoint.http_method |> to_string() |> String.upcase()} /api/v1/#{endpoint.app_name}/#{endpoint.action_name}`",
      details: endpoint.doc,
      endpoint: "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}",
      breaking: :none,
      migration: nil
    }
  end

  defp analyze_diff(from_ref, to_ref) do
    # Get git diff between refs
    case System.cmd("git", ["diff", "--name-only", from_ref, to_ref], stderr_to_stdout: true) do
      {output, 0} ->
        changed_files = String.split(output, "\n", trim: true)
        analyze_changed_files(changed_files, from_ref, to_ref)

      {error, _} ->
        IO.warn("Git diff failed: #{error}")
        []
    end
  end

  defp analyze_changed_files(files, from_ref, to_ref) do
    api_files = Enum.filter(files, &String.contains?(&1, "prismatic_api"))

    Enum.flat_map(api_files, fn file ->
      analyze_file_diff(file, from_ref, to_ref)
    end)
  end

  defp analyze_file_diff(file, from_ref, to_ref) do
    case System.cmd("git", ["diff", from_ref, to_ref, "--", file], stderr_to_stdout: true) do
      {diff, 0} ->
        parse_diff_for_changes(diff, file)

      _ ->
        []
    end
  end

  defp parse_diff_for_changes(diff, file) do
    lines = String.split(diff, "\n")
    added_lines = Enum.filter(lines, &String.starts_with?(&1, "+"))
    removed_lines = Enum.filter(lines, &String.starts_with?(&1, "-"))

    changes = []

    # Detect new @spec additions (new endpoints)
    changes =
      if Enum.any?(added_lines, &String.contains?(&1, "@spec")) do
        [
          %{
            type: :added,
            summary: "New function specification in #{file}",
            details: nil,
            endpoint: nil,
            breaking: :none,
            migration: nil
          }
          | changes
        ]
      else
        changes
      end

    # Detect @spec removals (removed endpoints)
    changes =
      if Enum.any?(removed_lines, &String.contains?(&1, "@spec")) do
        [
          %{
            type: :removed,
            summary: "Removed function specification in #{file}",
            details: "This may indicate a removed API endpoint",
            endpoint: nil,
            breaking: :major,
            migration: "Update client code to remove calls to this endpoint"
          }
          | changes
        ]
      else
        changes
      end

    # Detect parameter changes
    changes =
      if detect_parameter_change(added_lines, removed_lines) do
        [
          %{
            type: :changed,
            summary: "Parameter change detected in #{file}",
            details: nil,
            endpoint: nil,
            breaking: :minor,
            migration: "Review parameter requirements for affected endpoints"
          }
          | changes
        ]
      else
        changes
      end

    changes
  end

  defp detect_parameter_change(added, removed) do
    # Simple heuristic: if both added and removed lines contain similar @spec patterns
    added_specs = Enum.filter(added, &String.contains?(&1, "::"))
    removed_specs = Enum.filter(removed, &String.contains?(&1, "::"))

    added_specs != [] and removed_specs != []
  end

  # Private Functions - Endpoint Comparison

  defp endpoints_to_map(endpoints) do
    endpoints
    |> Enum.map(fn e ->
      key = "#{e.http_method}:/api/v1/#{e.app_name}/#{e.action_name}"
      {key, e}
    end)
    |> Map.new()
  end

  defp normalize_baseline(baseline) when is_map(baseline), do: baseline
  defp normalize_baseline(_), do: %{}

  defp detect_added(current, baseline) do
    current
    |> Map.keys()
    |> Enum.reject(&Map.has_key?(baseline, &1))
    |> Enum.map(fn key ->
      endpoint = Map.get(current, key)

      %{
        type: :added,
        summary: "New endpoint: `#{key}`",
        details: endpoint.doc,
        endpoint: key,
        breaking: :none,
        migration: nil
      }
    end)
  end

  defp detect_removed(current, baseline) do
    baseline
    |> Map.keys()
    |> Enum.reject(&Map.has_key?(current, &1))
    |> Enum.map(fn key ->
      %{
        type: :removed,
        summary: "Removed endpoint: `#{key}`",
        details: "This endpoint is no longer available",
        endpoint: key,
        breaking: :major,
        migration: "Remove all calls to #{key} from your client code"
      }
    end)
  end

  defp detect_changed(current, baseline) do
    current
    |> Map.keys()
    |> Enum.filter(&Map.has_key?(baseline, &1))
    |> Enum.flat_map(fn key ->
      current_endpoint = Map.get(current, key)
      baseline_endpoint = Map.get(baseline, key)
      compare_endpoints(key, current_endpoint, baseline_endpoint)
    end)
  end

  defp compare_endpoints(key, current, baseline) do
    changes = []

    # Check arity change
    changes =
      if current.arity != baseline.arity do
        [
          %{
            type: :changed,
            summary:
              "Parameter count changed for `#{key}`: #{baseline.arity} -> #{current.arity}",
            details: "The number of parameters has changed",
            endpoint: key,
            breaking: :major,
            migration: "Update your API calls to include the new required parameters"
          }
          | changes
        ]
      else
        changes
      end

    # Check HTTP method change
    changes =
      if current.http_method != baseline.http_method do
        [
          %{
            type: :changed,
            summary:
              "HTTP method changed for `#{key}`: #{baseline.http_method} -> #{current.http_method}",
            details: "The HTTP method has changed",
            endpoint: key,
            breaking: :major,
            migration:
              "Update your API client to use #{current.http_method |> to_string() |> String.upcase()} method"
          }
          | changes
        ]
      else
        changes
      end

    changes
  end

  # Private Functions - Formatting

  defp generate_summary(entries) do
    by_type = Enum.group_by(entries, & &1.type)

    parts =
      [:added, :changed, :deprecated, :removed, :fixed, :security]
      |> Enum.map(fn type ->
        count = Map.get(by_type, type, []) |> length()
        if count > 0, do: "#{count} #{type}", else: nil
      end)
      |> Enum.reject(&is_nil/1)

    if parts == [] do
      "No changes in this version."
    else
      "This release includes: #{Enum.join(parts, ", ")}."
    end
  end

  defp format_entries_markdown(entries) do
    by_type = Enum.group_by(entries, & &1.type)

    [:added, :changed, :deprecated, :removed, :fixed, :security]
    |> Enum.map(fn type ->
      type_entries = Map.get(by_type, type, [])

      if type_entries != [] do
        """
        ### #{type |> to_string() |> String.capitalize()}

        #{Enum.map_join(type_entries, "\n", &format_entry_line/1)}
        """
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.join("\n")
  end

  defp format_entry_line(entry) do
    breaking_badge =
      case entry.breaking do
        :major -> " **[BREAKING]**"
        :minor -> " *[minor breaking]*"
        :none -> ""
      end

    "- #{entry.summary}#{breaking_badge}"
  end

  defp format_breaking_changes_markdown([]), do: ""

  defp format_breaking_changes_markdown(changes) do
    """
    ### Breaking Changes

    > **Warning**: The following changes may require updates to your client code.

    #{Enum.map_join(changes, "\n\n", &format_breaking_change/1)}
    """
  end

  defp format_breaking_change(change) do
    """
    #### #{change.summary}

    #{change.details || "No additional details available."}

    **Migration**: #{change.migration || "No specific migration steps required."}
    """
  end

  defp generate_migration_steps(changes) do
    changes
    |> Enum.with_index(1)
    |> Enum.map(fn {change, index} ->
      """
      ### Step #{index}: #{change.summary}

      #{change.migration || "Review and update your code as needed."}
      """
    end)
    |> Enum.join("\n")
  end

  defp markdown_to_html(markdown) do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <title>API Changelog</title>
      <style>
        body { font-family: system-ui, sans-serif; max-width: 800px; margin: 0 auto; padding: 20px; }
        h1 { border-bottom: 2px solid #333; }
        h2 { color: #2563eb; }
        h3 { color: #4b5563; }
        code { background: #f4f4f4; padding: 2px 6px; border-radius: 3px; }
        blockquote { border-left: 4px solid #f59e0b; padding-left: 16px; color: #78350f; }
        li { margin: 8px 0; }
      </style>
    </head>
    <body>
    <pre>#{markdown}</pre>
    </body>
    </html>
    """
  end
end
