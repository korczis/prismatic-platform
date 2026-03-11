defmodule Sparkline.Api.BreakingChangeDetector do
  @moduledoc """
  Detects breaking changes in API specifications to enforce versioning policy.

  This module compares API specifications to identify changes that would
  require a new major version according to the versioning policy.
  """

  # @breaking_change_types [
  #   :field_removed,
  #   :field_renamed,
  #   :type_changed,
  #   :validation_stricter,
  #   :endpoint_removed,
  #   :method_changed,
  #   :path_changed,
  #   :required_field_added,
  #   :enum_value_removed,
  #   :error_format_changed
  # ]

  # @non_breaking_change_types [
  #   :field_added,
  #   :optional_field_added,
  #   :endpoint_added,
  #   :enum_value_added,
  #   :validation_looser,
  #   :performance_improved,
  #   :bug_fixed,
  #   :documentation_updated
  # ]

  @doc """
  Compares two API specifications and detects breaking changes.

  ## Parameters

  - `old_spec` - The current/old API specification
  - `new_spec` - The proposed/new API specification

  ## Returns

  ```elixir
  {:ok, %{
    breaking_changes: [],
    non_breaking_changes: [],
    requires_version_bump: false
  }}
  ```
  """
  def detect_changes(old_spec, new_spec) do
    breaking = detect_breaking_changes(old_spec, new_spec)
    non_breaking = detect_non_breaking_changes(old_spec, new_spec)

    result = %{
      breaking_changes: breaking,
      non_breaking_changes: non_breaking,
      requires_version_bump: Enum.any?(breaking),
      summary: generate_summary(breaking, non_breaking)
    }

    {:ok, result}
  end

  @doc """
  Validates that a change set is compatible with the current API version.

  ## Parameters

  - `changes` - List of proposed changes
  - `version` - Current API version

  ## Returns

  ```elixir
  {:ok, :compatible} | {:error, {:incompatible, reasons}}
  ```
  """
  def validate_compatibility(changes, version \\ "v1") do
    case analyze_changes(changes, version) do
      {:ok, :compatible} ->
        {:ok, :compatible}

      {:error, reasons} ->
        {:error, {:incompatible, reasons}}
    end
  end

  @doc """
  Generates a compatibility report for proposed changes.
  """
  def compatibility_report(old_spec, new_spec) do
    with {:ok, analysis} <- detect_changes(old_spec, new_spec) do
      report = %{
        timestamp: DateTime.utc_now(),
        requires_version_bump: analysis.requires_version_bump,
        breaking_changes: format_breaking_changes(analysis.breaking_changes),
        non_breaking_changes: format_non_breaking_changes(analysis.non_breaking_changes),
        recommendations: generate_recommendations(analysis),
        migration_required: analysis.requires_version_bump,
        estimated_impact: estimate_impact(analysis)
      }

      {:ok, report}
    end
  end

  # Private functions

  defp detect_breaking_changes(old_spec, new_spec) do
    changes = []

    # Check for removed fields
    changes = changes ++ detect_removed_fields(old_spec, new_spec)

    # Check for type changes
    changes = changes ++ detect_type_changes(old_spec, new_spec)

    # Check for renamed fields
    changes = changes ++ detect_renamed_fields(old_spec, new_spec)

    # Check for stricter validation
    changes = changes ++ detect_stricter_validation(old_spec, new_spec)

    # Check for removed endpoints
    changes = changes ++ detect_removed_endpoints(old_spec, new_spec)

    changes
  end

  defp detect_non_breaking_changes(old_spec, new_spec) do
    changes = []

    # Check for added fields
    changes = changes ++ detect_added_fields(old_spec, new_spec)

    # Check for new endpoints
    changes = changes ++ detect_added_endpoints(old_spec, new_spec)

    # Check for looser validation
    changes = changes ++ detect_looser_validation(old_spec, new_spec)

    changes
  end

  defp detect_removed_fields(old_spec, new_spec) do
    old_fields = extract_fields(old_spec)
    new_fields = extract_fields(new_spec)

    removed = MapSet.difference(old_fields, new_fields)

    Enum.map(removed, fn field ->
      %{
        type: :field_removed,
        severity: :breaking,
        field: field,
        description: "Field '#{field}' was removed from the API"
      }
    end)
  end

  defp detect_type_changes(old_spec, new_spec) do
    old_types = extract_field_types(old_spec)
    new_types = extract_field_types(new_spec)

    Enum.reduce(old_types, [], fn {field, old_type}, acc ->
      case Map.get(new_types, field) do
        nil ->
          acc

        ^old_type ->
          acc

        new_type ->
          change = %{
            type: :type_changed,
            severity: :breaking,
            field: field,
            old_type: old_type,
            new_type: new_type,
            description: "Field '#{field}' type changed from #{old_type} to #{new_type}"
          }

          [change | acc]
      end
    end)
  end

  defp detect_renamed_fields(_old_spec, _new_spec) do
    # Complex heuristic: detect fields that disappeared and similar ones that appeared
    # For now, return empty list
    []
  end

  defp detect_stricter_validation(_old_spec, _new_spec) do
    # Check if validation rules became more restrictive
    []
  end

  defp detect_removed_endpoints(old_spec, new_spec) do
    old_endpoints = extract_endpoints(old_spec)
    new_endpoints = extract_endpoints(new_spec)

    removed = MapSet.difference(old_endpoints, new_endpoints)

    Enum.map(removed, fn endpoint ->
      %{
        type: :endpoint_removed,
        severity: :breaking,
        endpoint: endpoint,
        description: "Endpoint '#{endpoint}' was removed from the API"
      }
    end)
  end

  defp detect_added_fields(old_spec, new_spec) do
    old_fields = extract_fields(old_spec)
    new_fields = extract_fields(new_spec)

    added = MapSet.difference(new_fields, old_fields)

    Enum.map(added, fn field ->
      %{
        type: :field_added,
        severity: :non_breaking,
        field: field,
        description: "Field '#{field}' was added to the API"
      }
    end)
  end

  defp detect_added_endpoints(old_spec, new_spec) do
    old_endpoints = extract_endpoints(old_spec)
    new_endpoints = extract_endpoints(new_spec)

    added = MapSet.difference(new_endpoints, old_endpoints)

    Enum.map(added, fn endpoint ->
      %{
        type: :endpoint_added,
        severity: :non_breaking,
        endpoint: endpoint,
        description: "Endpoint '#{endpoint}' was added to the API"
      }
    end)
  end

  defp detect_looser_validation(_old_spec, _new_spec) do
    # Check if validation rules became less restrictive
    []
  end

  defp extract_fields(spec) when is_map(spec) do
    spec
    |> Map.get(:fields, %{})
    |> Map.keys()
    |> MapSet.new()
  end

  defp extract_fields(_), do: MapSet.new()

  defp extract_field_types(spec) when is_map(spec) do
    spec
    |> Map.get(:fields, %{})
    |> Enum.map(fn {key, value} -> {key, Map.get(value, :type)} end)
    |> Map.new()
  end

  defp extract_field_types(_), do: %{}

  defp extract_endpoints(spec) when is_map(spec) do
    spec
    |> Map.get(:endpoints, [])
    |> MapSet.new()
  end

  defp extract_endpoints(_), do: MapSet.new()

  defp analyze_changes(changes, _version) do
    breaking = Enum.filter(changes, &(&1[:severity] == :breaking))

    if Enum.any?(breaking) do
      {:error, breaking}
    else
      {:ok, :compatible}
    end
  end

  defp format_breaking_changes(changes) do
    Enum.map(changes, fn change ->
      %{
        type: change.type,
        description: change.description,
        action_required: suggest_action(change)
      }
    end)
  end

  defp format_non_breaking_changes(changes) do
    Enum.map(changes, fn change ->
      %{
        type: change.type,
        description: change.description
      }
    end)
  end

  defp suggest_action(%{type: :field_removed} = change) do
    "Create new API version or restore field '#{change.field}'"
  end

  defp suggest_action(%{type: :type_changed} = change) do
    "Create new API version or revert type change for '#{change.field}'"
  end

  defp suggest_action(%{type: :endpoint_removed} = change) do
    "Create new API version or restore endpoint '#{change.endpoint}'"
  end

  defp suggest_action(_change) do
    "Review change and create new API version if necessary"
  end

  defp generate_recommendations(analysis) do
    if analysis.requires_version_bump do
      [
        "Create a new API version (v2) for these breaking changes",
        "Update documentation to reflect the new version",
        "Provide migration guide for existing clients",
        "Maintain v1 support for at least 24 months",
        "Communicate changes to all API consumers"
      ]
    else
      [
        "Changes are backward compatible",
        "Can be deployed to existing v1 API",
        "Update documentation to reflect new features",
        "No client migration required"
      ]
    end
  end

  defp estimate_impact(analysis) do
    breaking_count = Enum.count(analysis.breaking_changes)

    cond do
      breaking_count == 0 -> :none
      breaking_count <= 2 -> :low
      breaking_count <= 5 -> :medium
      breaking_count <= 10 -> :high
      true -> :critical
    end
  end

  defp generate_summary(breaking, non_breaking) do
    breaking_count = Enum.count(breaking)
    non_breaking_count = Enum.count(non_breaking)

    %{
      total_changes: breaking_count + non_breaking_count,
      breaking_count: breaking_count,
      non_breaking_count: non_breaking_count,
      version_bump_required: breaking_count > 0
    }
  end
end
