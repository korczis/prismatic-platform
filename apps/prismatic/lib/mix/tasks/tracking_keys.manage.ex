defmodule Mix.Tasks.TrackingKeys.Manage do
  @moduledoc """
  Mix task for managing workspace tracking keys for visitor intelligence.

  ## Usage

    # Create a new tracking key
    mix tracking_keys.manage create --workspace-id "my-workspace" --name "Production Key"

    # List all tracking keys for a workspace
    mix tracking_keys.manage list --workspace-id "my-workspace"

    # Deactivate a tracking key
    mix tracking_keys.manage deactivate --key-id 123

    # Rotate a tracking key (creates new, optionally deactivates old)
    mix tracking_keys.manage rotate --key-id 123 [--keep-old]

    # Get statistics for a workspace
    mix tracking_keys.manage stats --workspace-id "my-workspace"

    # Clean up unused keys older than N days
    mix tracking_keys.manage cleanup [--days 90]
  """

  use Mix.Task
  alias Prismatic.Accounts.TrackingKeys

  @shortdoc "Manage workspace tracking keys for visitor intelligence"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    case parse_args(args) do
      {:create, opts} ->
        create_key(opts)

      {:list, opts} ->
        list_keys(opts)

      {:deactivate, opts} ->
        deactivate_key(opts)

      {:rotate, opts} ->
        rotate_key(opts)

      {:stats, opts} ->
        show_stats(opts)

      {:cleanup, opts} ->
        cleanup_keys(opts)

      {:error, message} ->
        Mix.shell().error(message)
        Mix.shell().info("\n" <> @moduledoc)
    end
  end

  defp parse_args(["create" | rest]) do
    {opts, _, _} =
      OptionParser.parse(rest,
        strict: [workspace_id: :string, name: :string]
      )

    case Keyword.get(opts, :workspace_id) do
      nil -> {:error, "Error: --workspace-id is required for create"}
      workspace_id -> {:create, Keyword.put(opts, :workspace_id, workspace_id)}
    end
  end

  defp parse_args(["list" | rest]) do
    {opts, _, _} =
      OptionParser.parse(rest,
        strict: [workspace_id: :string]
      )

    case Keyword.get(opts, :workspace_id) do
      nil -> {:error, "Error: --workspace-id is required for list"}
      workspace_id -> {:list, Keyword.put(opts, :workspace_id, workspace_id)}
    end
  end

  defp parse_args(["deactivate" | rest]) do
    {opts, _, _} =
      OptionParser.parse(rest,
        strict: [key_id: :integer]
      )

    case Keyword.get(opts, :key_id) do
      nil -> {:error, "Error: --key-id is required for deactivate"}
      key_id -> {:deactivate, Keyword.put(opts, :key_id, key_id)}
    end
  end

  defp parse_args(["rotate" | rest]) do
    {opts, _, _} =
      OptionParser.parse(rest,
        strict: [key_id: :integer, keep_old: :boolean]
      )

    case Keyword.get(opts, :key_id) do
      nil -> {:error, "Error: --key-id is required for rotate"}
      _key_id -> {:rotate, opts}
    end
  end

  defp parse_args(["stats" | rest]) do
    {opts, _, _} =
      OptionParser.parse(rest,
        strict: [workspace_id: :string]
      )

    case Keyword.get(opts, :workspace_id) do
      nil -> {:error, "Error: --workspace-id is required for stats"}
      workspace_id -> {:stats, Keyword.put(opts, :workspace_id, workspace_id)}
    end
  end

  defp parse_args(["cleanup" | rest]) do
    {opts, _, _} =
      OptionParser.parse(rest,
        strict: [days: :integer]
      )

    {:cleanup, opts}
  end

  defp parse_args(_) do
    {:error, "Invalid command. Use create, list, deactivate, rotate, stats, or cleanup."}
  end

  defp create_key(opts) do
    workspace_id = Keyword.get(opts, :workspace_id)
    name = Keyword.get(opts, :name)

    attrs = %{
      workspace_id: workspace_id,
      name: name
    }

    case TrackingKeys.create_tracking_key(attrs) do
      {:ok, key} ->
        Mix.shell().info("""
        ✅ Tracking key created successfully!

        Workspace ID: #{key.workspace_id}
        Key ID:       #{key.id}
        Name:         #{key.name || "Unnamed"}
        Tracking Key: #{key.tracking_key}
        Status:       #{if key.active, do: "Active", else: "Inactive"}
        Created:      #{key.inserted_at}

        🔐 Keep this key secure! It will be used in the X-Hawkeye-Key header for authentication.
        """)

      {:error, changeset} ->
        Mix.shell().error("Failed to create tracking key:")

        Enum.each(changeset.errors, fn {field, {msg, _}} ->
          Mix.shell().error("  #{field}: #{msg}")
        end)
    end
  end

  defp list_keys(opts) do
    workspace_id = Keyword.get(opts, :workspace_id)
    keys = TrackingKeys.list_workspace_keys(workspace_id)

    if Enum.empty?(keys) do
      Mix.shell().info("No tracking keys found for workspace: #{workspace_id}")
    else
      Mix.shell().info("""
      Tracking keys for workspace: #{workspace_id}
      ═══════════════════════════════════════════════════════════════════════════════
      """)

      Enum.each(keys, fn key ->
        status = if key.active, do: "✅ Active", else: "❌ Inactive"
        last_used = format_last_used(key.last_used_at)

        Mix.shell().info("""
        ID: #{key.id} | #{status}
        Name:       #{key.name || "Unnamed"}
        Key:        #{String.slice(key.tracking_key, 0, 20)}...
        Last Used:  #{last_used}
        Created:    #{format_datetime(key.inserted_at)}
        ───────────────────────────────────────────────────────────────────────────────
        """)
      end)
    end
  end

  defp deactivate_key(opts) do
    key_id = Keyword.get(opts, :key_id)

    case TrackingKeys.deactivate_key(key_id) do
      {:ok, key} ->
        Mix.shell().info("""
        ✅ Tracking key deactivated successfully!

        Key ID:       #{key.id}
        Workspace ID: #{key.workspace_id}
        Name:         #{key.name || "Unnamed"}
        Status:       Inactive
        """)

      {:error, :not_found} ->
        Mix.shell().error("Error: Tracking key with ID #{key_id} not found")

      {:error, changeset} ->
        Mix.shell().error("Failed to deactivate tracking key:")

        Enum.each(changeset.errors, fn {field, {msg, _}} ->
          Mix.shell().error("  #{field}: #{msg}")
        end)
    end
  end

  defp rotate_key(opts) do
    key_id = Keyword.get(opts, :key_id)
    keep_old = Keyword.get(opts, :keep_old, false)

    case TrackingKeys.rotate_key(key_id, not keep_old) do
      {:ok, new_key} ->
        Mix.shell().info("""
        ✅ Tracking key rotated successfully!

        New Key ID:   #{new_key.id}
        Workspace ID: #{new_key.workspace_id}
        Name:         #{new_key.name || "Unnamed"}
        New Key:      #{new_key.tracking_key}
        Old Key:      #{if keep_old, do: "Still active", else: "Deactivated"}

        🔐 Update your applications to use the new tracking key.
        """)

      {:error, :not_found} ->
        Mix.shell().error("Error: Tracking key with ID #{key_id} not found")

      {:error, reason} ->
        Mix.shell().error("Failed to rotate tracking key: #{inspect(reason)}")
    end
  end

  defp show_stats(opts) do
    workspace_id = Keyword.get(opts, :workspace_id)
    stats = TrackingKeys.get_workspace_key_stats(workspace_id)

    Mix.shell().info("""
    📊 Tracking Key Statistics for workspace: #{workspace_id}
    ═══════════════════════════════════════════════════════════════════════════════

    Total Keys:        #{stats.total_keys}
    Active Keys:       #{stats.active_keys}
    Inactive Keys:     #{stats.inactive_keys}
    Recently Used:     #{stats.recently_used} (last 24h)
    """)
  end

  defp cleanup_keys(opts) do
    days = Keyword.get(opts, :days, 90)

    Mix.shell().info("Cleaning up inactive tracking keys unused for #{days} days...")

    {count, _} = TrackingKeys.cleanup_unused_keys(days)

    Mix.shell().info("""
    ✅ Cleanup completed!

    Removed #{count} inactive tracking key(s).
    """)
  end

  defp format_datetime(nil), do: "Never"
  defp format_datetime(dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")

  defp format_last_used(nil), do: "Never"

  defp format_last_used(dt) do
    diff_seconds = DateTime.diff(DateTime.utc_now(), dt, :second)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86400)}d ago"
    end
  end
end
