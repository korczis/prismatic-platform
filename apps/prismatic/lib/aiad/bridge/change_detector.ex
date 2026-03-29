defmodule AIAD.Bridge.ChangeDetector do
  @moduledoc """
  Detect and track changes between AIAD states.

  Provides comprehensive change detection for sync operations:
  - Added agents
  - Removed agents
  - Modified agents
  - Metadata updates

  ## Examples

      # Detect changes
      {:ok, changes} = AIAD.Bridge.ChangeDetector.detect_changes(current, previous)

      # Generate summary
      summary = AIAD.Bridge.ChangeDetector.change_summary(changes)
      IO.puts(summary)
  """

  @doc """
  Detect changes between current and previous state.

  ## Returns

  - `{:ok, changes}` - Map of detected changes
  - `{:error, reason}` - Detection failed
  """
  @spec detect_changes(current :: map(), previous :: map()) ::
          {:ok, map()} | {:error, term()}
  def detect_changes(current, previous) do
    try do
      current_agents = extract_agents(current)
      previous_agents = extract_agents(previous)

      added = find_added_agents(current_agents, previous_agents)
      removed = find_removed_agents(current_agents, previous_agents)
      modified = find_modified_agents(current_agents, previous_agents)

      changes = %{
        added: added,
        removed: removed,
        modified: modified,
        unchanged: count_unchanged(current_agents, previous_agents, modified),
        total_changes: length(added) + length(removed) + length(modified),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, changes}
    rescue
      e in [RuntimeError, ArgumentError, KeyError] -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Generate human-readable change summary.
  """
  @spec change_summary(changes :: map()) :: String.t()
  def change_summary(changes) do
    lines = [
      "=== Change Summary ===",
      "",
      "Timestamp: #{format_timestamp(changes.timestamp)}",
      "",
      "Changes Detected:",
      "  ✓ #{length(changes.added)} agent(s) added",
      "  ✓ #{length(changes.removed)} agent(s) removed",
      "  ✓ #{length(changes.modified)} agent(s) modified",
      "  ✓ #{changes.unchanged} agent(s) unchanged",
      "",
      "Total Changes: #{changes.total_changes}"
    ]

    # Added agents details
    lines =
      if changes.added != [] do
        added_lines =
          Enum.map(changes.added, fn change ->
            "  + #{change.agent_id} (v#{change.details.version})"
          end)

        lines
        |> Kernel.++(["", "Added Agents:"])
        |> Kernel.++(added_lines)
      else
        lines
      end

    # Removed agents details
    lines =
      if changes.removed != [] do
        removed_lines =
          Enum.map(changes.removed, fn change ->
            "  - #{change.agent_id} (last v#{change.last_known_version})"
          end)

        lines
        |> Kernel.++(["", "Removed Agents:"])
        |> Kernel.++(removed_lines)
      else
        lines
      end

    # Modified agents details
    lines =
      if changes.modified != [] do
        modified_lines =
          Enum.map(changes.modified, fn change ->
            change_desc = format_changes(change.changes)
            "  ~ #{change.agent_id}: #{change_desc}"
          end)

        lines
        |> Kernel.++(["", "Modified Agents:"])
        |> Kernel.++(modified_lines)
      else
        lines
      end

    Enum.join(lines, "\n")
  end

  @doc """
  Save change history to file.

  ## Options

  - `:dir` - History directory (default: ".aiad/.sync/history/")
  - `:format` - Output format (:json, :markdown) (default: :json)
  """
  @spec save_history(changes :: map(), opts :: keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def save_history(changes, opts \\ []) do
    dir = Keyword.get(opts, :dir, ".aiad/.sync/history/")
    format = Keyword.get(opts, :format, :json)

    try do
      File.mkdir_p!(dir)

      timestamp = format_timestamp_filename(changes.timestamp)
      filename = "#{timestamp}-changes.#{format}"
      filepath = Path.join(dir, filename)

      content =
        case format do
          :json -> JSON.encode!(changes)
          :markdown -> change_summary(changes)
          _ -> JSON.encode!(changes)
        end

      File.write!(filepath, content)

      {:ok, filepath}
    rescue
      e in [File.Error, Jason.EncodeError, RuntimeError] -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Load change history from file.
  """
  @spec load_history(filepath :: String.t()) ::
          {:ok, map()} | {:error, term()}
  def load_history(filepath) do
    try do
      content = File.read!(filepath)

      changes =
        if String.ends_with?(filepath, ".json") do
          JSON.decode(content)
        else
          {:error, "Only JSON format supported for loading"}
        end

      case changes do
        {:ok, data} -> {:ok, data}
        {:error, reason} -> {:error, reason}
      end
    rescue
      e in [File.Error, Jason.DecodeError, RuntimeError] -> {:error, Exception.message(e)}
    end
  end

  # Private functions

  defp extract_agents(state) do
    agents = Map.get(state, :agents) || Map.get(state, "agents") || %{}

    Enum.into(agents, %{}, fn {id, agent} ->
      agent_with_id =
        agent
        |> Map.put("id", id)
        |> Map.put(:id, id)

      {id, agent_with_id}
    end)
  end

  defp find_added_agents(current, previous) do
    current_ids = Map.keys(current)
    previous_ids = Map.keys(previous)

    added_ids = current_ids -- previous_ids

    Enum.map(added_ids, fn id ->
      agent = Map.get(current, id)
      version = get_field(agent, "version") || get_field(agent, :version) || "0.0.0"
      roles = get_field(agent, "roles") || get_field(agent, :roles) || []

      %{
        type: :added,
        agent_id: id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: :aiad,
        details: %{
          version: version,
          roles: roles
        }
      }
    end)
  end

  defp find_removed_agents(current, previous) do
    current_ids = Map.keys(current)
    previous_ids = Map.keys(previous)

    removed_ids = previous_ids -- current_ids

    Enum.map(removed_ids, fn id ->
      agent = Map.get(previous, id)
      version = get_field(agent, "version") || get_field(agent, :version) || "0.0.0"

      %{
        type: :removed,
        agent_id: id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: :aiad,
        last_known_version: version
      }
    end)
  end

  defp find_modified_agents(current, previous) do
    current_ids = Map.keys(current)
    previous_ids = Map.keys(previous)
    common_ids = current_ids -- (current_ids -- previous_ids)

    Enum.flat_map(common_ids, fn id ->
      current_agent = Map.get(current, id)
      previous_agent = Map.get(previous, id)

      changes = detect_agent_changes(current_agent, previous_agent)

      if changes != %{} do
        [
          %{
            type: :modified,
            agent_id: id,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
            source: :aiad,
            changes: changes
          }
        ]
      else
        []
      end
    end)
  end

  defp detect_agent_changes(current, previous) do
    []
    |> detect_version_changes(current, previous)
    |> detect_list_changes(:roles, current, previous)
    |> detect_list_changes(:capabilities, current, previous)
    |> detect_description_changes(current, previous)
    |> detect_metadata_changes_wrapper(current, previous)
    |> Enum.into(%{})
  end

  defp detect_metadata_changes(current, previous) do
    changes = %{}

    fields = [
      :authority,
      :classification,
      :specialization,
      "authority",
      "classification",
      "specialization"
    ]

    Enum.reduce(fields, changes, fn field, acc ->
      current_value = Map.get(current, field)
      previous_value = Map.get(previous, field)

      if current_value != previous_value and not is_nil(current_value) do
        Map.put(acc, field, %{old: previous_value, new: current_value})
      else
        acc
      end
    end)
  end

  defp count_unchanged(current, previous, modified) do
    current_ids = Map.keys(current)
    previous_ids = Map.keys(previous)
    common_ids = current_ids -- (current_ids -- previous_ids)
    modified_ids = Enum.map(modified, fn m -> m.agent_id end)

    length(common_ids -- modified_ids)
  end

  defp format_changes(changes) do
    [
      format_version_change(changes),
      format_roles_change(changes),
      format_capabilities_change(changes),
      format_description_change(changes),
      format_metadata_change(changes)
    ]
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> "unknown changes"
      parts -> Enum.join(parts, ", ")
    end
  end

  defp format_version_change(changes) do
    if Map.has_key?(changes, :version) do
      v = changes.version
      "version #{v.old} → #{v.new}"
    end
  end

  defp format_roles_change(changes) do
    if Map.has_key?(changes, :roles) do
      r = changes.roles

      [
        if(r.added != [], do: "+#{length(r.added)} roles"),
        if(r.removed != [], do: "-#{length(r.removed)} roles")
      ]
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        parts -> Enum.join(parts, ", ")
      end
    end
  end

  defp format_capabilities_change(changes) do
    if Map.has_key?(changes, :capabilities) do
      c = changes.capabilities

      [
        if(c.added != [], do: "+#{length(c.added)} caps"),
        if(c.removed != [], do: "-#{length(c.removed)} caps")
      ]
      |> Enum.reject(&is_nil/1)
      |> case do
        [] -> nil
        parts -> Enum.join(parts, ", ")
      end
    end
  end

  defp format_description_change(changes) do
    if Map.has_key?(changes, :description), do: "description changed"
  end

  defp format_metadata_change(changes) do
    if Map.has_key?(changes, :metadata) and map_size(changes.metadata) > 0 do
      "metadata updated"
    end
  end

  defp format_timestamp(timestamp) do
    if is_struct(timestamp, DateTime) do
      DateTime.to_iso8601(timestamp)
    else
      to_string(timestamp)
    end
  end

  defp format_timestamp_filename(timestamp) do
    if is_struct(timestamp, DateTime) do
      timestamp
      |> DateTime.to_iso8601()
      |> String.replace(":", "-")
      |> String.replace(".", "-")
    else
      timestamp
      |> to_string()
      |> String.replace(":", "-")
      |> String.replace(".", "-")
    end
  end

  defp get_field(map, key) when is_map(map) do
    Map.get(map, key)
  end

  defp get_field(_, _), do: nil

  # Helper functions for detect_agent_changes

  defp detect_version_changes(acc, current, previous) do
    current_version = get_field(current, "version") || get_field(current, :version)
    previous_version = get_field(previous, "version") || get_field(previous, :version)

    if current_version != previous_version do
      [{:version, %{old: previous_version, new: current_version}} | acc]
    else
      acc
    end
  end

  defp detect_list_changes(acc, field_name, current, previous) do
    field_str = to_string(field_name)
    current_list = get_field(current, field_str) || get_field(current, field_name) || []
    previous_list = get_field(previous, field_str) || get_field(previous, field_name) || []

    added = current_list -- previous_list
    removed = previous_list -- current_list

    if added != [] or removed != [] do
      [{field_name, %{added: added, removed: removed}} | acc]
    else
      acc
    end
  end

  defp detect_description_changes(acc, current, previous) do
    current_desc = get_field(current, "description") || get_field(current, :description)
    previous_desc = get_field(previous, "description") || get_field(previous, :description)

    if current_desc != previous_desc do
      change_info = %{
        changed: true,
        old_length: String.length(previous_desc || ""),
        new_length: String.length(current_desc || "")
      }

      [{:description, change_info} | acc]
    else
      acc
    end
  end

  defp detect_metadata_changes_wrapper(acc, current, previous) do
    current_metadata = get_field(current, "metadata") || get_field(current, :metadata) || %{}
    previous_metadata = get_field(previous, "metadata") || get_field(previous, :metadata) || %{}

    metadata_changes = detect_metadata_changes(current_metadata, previous_metadata)

    if metadata_changes != %{} do
      [{:metadata, metadata_changes} | acc]
    else
      acc
    end
  end
end
