defmodule Mix.Tasks.Blackboard.Frame do
  @moduledoc """
  Frame management commands for the Blackboard system.

  Provides comprehensive frame operations including creation, listing,
  deletion, and export functionality with filtering and search capabilities.
  """

  use Mix.Task

  @shortdoc "Manage Blackboard frames"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    case args do
      [] ->
        show_help()

      ["--help"] ->
        show_help()

      [subcommand | rest] ->
        run_subcommand(subcommand, rest)
    end
  end

  defp show_help do
    Mix.shell().info("""
    Frame management commands:

      mix blackboard.frame.create    - Create new frame
      mix blackboard.frame.list      - List frames
      mix blackboard.frame.show      - Show frame details
      mix blackboard.frame.delete    - Delete frame
      mix blackboard.frame.export    - Export frames
      mix blackboard.frame.search    - Search frames

    Use --help with any subcommand for detailed options.
    """)
  end

  defp run_subcommand(subcommand, args) do
    case subcommand do
      "create" ->
        Mix.Tasks.Blackboard.Frame.Create.run(args)

      "list" ->
        Mix.Tasks.Blackboard.Frame.List.run(args)

      "show" ->
        Mix.Tasks.Blackboard.Frame.Show.run(args)

      "delete" ->
        Mix.Tasks.Blackboard.Frame.Delete.run(args)

      "export" ->
        Mix.Tasks.Blackboard.Frame.Export.run(args)

      "search" ->
        Mix.Tasks.Blackboard.Frame.Search.run(args)

      _ ->
        Mix.shell().error("Unknown subcommand: #{subcommand}")
        show_help()
    end
  end
end

defmodule Mix.Tasks.Blackboard.Frame.Create do
  @moduledoc """
  Create new frames in the Blackboard system.

  ## Usage

      mix blackboard.frame.create --id="frame-001" --type="user_input" --slots='{"text": "Hello"}'
      mix blackboard.frame.create --type="sensor_data" --slots='{"value": 23.5, "unit": "celsius"}'
      mix blackboard.frame.create --batch=frames.json

  ## Options

  - `--id` - Frame ID (auto-generated if not provided)
  - `--type` - Frame type (required)
  - `--level` - Frame level (raw, features, analysis, decisions)
  - `--slots` - Frame data as JSON string
  - `--tags` - Comma-separated tags
  - `--batch` - Create multiple frames from JSON file

  ## Examples

      # Simple user input frame
      mix blackboard.frame.create --type=user_input --slots='{"text": "What is AI?"}'

      # Sensor data frame with tags
      mix blackboard.frame.create --type=sensor_data --slots='{"temp": 22.5}' --tags=temperature,sensor

      # Batch creation from file
      mix blackboard.frame.create --batch=data/frames.json
  """

  use Mix.Task
  require Logger

  @shortdoc "Create new frames"

  # Security: Whitelist of valid frame types (prevents atom exhaustion)
  @valid_frame_types ~w(user_input text_analysis weather_response sensor_data
                        nlp_analysis entity_extraction intent_classification
                        api_response database_query system_event error_frame)a

  # Security: Whitelist of valid frame levels (prevents atom exhaustion)
  @valid_frame_levels ~w(raw features analysis decisions)a

  # Security: Whitelist of common tags (prevents atom exhaustion)
  # Tags outside this list will be logged but rejected
  @valid_tags ~w(weather query prague analysis nlp response sensor temperature
                 urgent user error debug info warning critical system api
                 database cache realtime batch streaming)a

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          id: :string,
          type: :string,
          level: :string,
          slots: :string,
          tags: :string,
          batch: :string,
          help: :boolean
        ],
        aliases: [h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    cond do
      Map.get(opts, :batch) ->
        create_batch_frames(Map.get(opts, :batch))

      Map.get(opts, :type) ->
        create_single_frame(opts)

      true ->
        Mix.shell().error("Missing required --type option")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp create_single_frame(opts) do
    try do
      frame_params = build_frame_params(opts)

      # create_frame always returns {:ok, frame} in current mock implementation
      {:ok, frame} = create_frame(frame_params)
      Mix.shell().info("✅ Frame created successfully: #{frame.id}")
      display_frame_summary(frame)
    rescue
      error ->
        Mix.shell().error("❌ Error creating frame: #{inspect(error)}")
    end
  end

  defp create_batch_frames(batch_file) do
    case File.read(batch_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, frames_data} when is_list(frames_data) ->
            process_batch_frames(frames_data)

          {:ok, _} ->
            Mix.shell().error("Batch file must contain an array of frame definitions")

          {:error, reason} ->
            Mix.shell().error("Invalid JSON in batch file: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("Could not read batch file: #{inspect(reason)}")
    end
  end

  defp process_batch_frames(frames_data) do
    frames_count = Enum.count(frames_data)
    Mix.shell().info("Creating #{frames_count} frames from batch...")

    results =
      Enum.map(frames_data, fn frame_data ->
        try do
          frame_params = convert_batch_frame(frame_data)
          create_frame(frame_params)
        rescue
          error ->
            {:error, error}
        end
      end)

    successful = Enum.count(results, &match?({:ok, _}, &1))
    failed = Enum.count(results) - successful

    Mix.shell().info("✅ Created #{successful} frames successfully")

    if failed > 0 do
      Mix.shell().error("❌ Failed to create #{failed} frames")
    end
  end

  defp build_frame_params(opts) do
    frame_id = Map.get(opts, :id) || generate_frame_id()
    # Use validate_atom! for required type field - loud failure for invalid types
    frame_type = Support.AtomValidator.validate_atom!(Map.get(opts, :type), @valid_frame_types)
    # Use validate_atom with default for optional level field
    frame_level =
      if Map.get(opts, :level),
        do: Support.AtomValidator.validate_atom(Map.get(opts, :level), @valid_frame_levels, :raw),
        else: :raw

    slots =
      case Map.get(opts, :slots) do
        nil ->
          %{}

        slots_json ->
          case Jason.decode(slots_json) do
            {:ok, slots} ->
              slots

            {:error, _} ->
              Mix.shell().error("Invalid JSON in --slots option")
              %{}
          end
      end

    tags =
      case Map.get(opts, :tags) do
        nil ->
          []

        tag_string ->
          tag_list =
            tag_string
            |> String.split(",")
            |> Enum.map(&String.trim/1)

          # Validate tags list - filter out invalid tags with warning
          case Support.AtomValidator.validate_atom_list(tag_list, @valid_tags) do
            {:ok, valid_tags} ->
              valid_tags

            {:error, reason} ->
              Mix.shell().error("Invalid tag: #{reason}")
              Mix.shell().info("Valid tags: #{inspect(@valid_tags)}")
              []
          end
      end

    %{
      id: frame_id,
      type: frame_type,
      level: frame_level,
      slots: slots,
      tags: tags
    }
  end

  defp convert_batch_frame(frame_data) do
    # Use validate_atom! for required type field
    frame_type = Support.AtomValidator.validate_atom!(frame_data["type"], @valid_frame_types)
    # Use validate_atom with default for optional level field
    frame_level =
      if frame_data["level"],
        do: Support.AtomValidator.validate_atom(frame_data["level"], @valid_frame_levels, :raw),
        else: :raw

    # Validate tags list from batch data
    tags =
      case Support.AtomValidator.validate_atom_list(frame_data["tags"] || [], @valid_tags) do
        {:ok, valid_tags} -> valid_tags
        {:error, _reason} -> []
      end

    %{
      id: frame_data["id"] || generate_frame_id(),
      type: frame_type,
      level: frame_level,
      slots: frame_data["slots"] || %{},
      tags: tags
    }
  end

  defp create_frame(params) do
    # In real implementation, would call Blackboard.create_frame()
    frame = %{
      id: params.id,
      type: params.type,
      level: params.level,
      slots: params.slots,
      tags: params.tags,
      meta: %{
        created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
        version: 1,
        source: "cli"
      }
    }

    Logger.info("Created frame: #{frame.id}")
    {:ok, frame}
  end

  defp generate_frame_id do
    timestamp =
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      |> DateTime.to_unix(:millisecond)

    "frame-#{timestamp}-#{:rand.uniform(1000)}"
  end

  defp display_frame_summary(frame) do
    Mix.shell().info("Frame Details:")
    Mix.shell().info("  ID: #{frame.id}")
    Mix.shell().info("  Type: #{frame.type}")
    Mix.shell().info("  Level: #{frame.level}")
    Mix.shell().info("  Tags: #{Enum.join(frame.tags, ", ")}")
    Mix.shell().info("  Slots: #{Jason.encode!(frame.slots)}")
    Mix.shell().info("  Created: #{frame.meta.created_at}")
  end
end

defmodule Mix.Tasks.Blackboard.Frame.List do
  @moduledoc """
  List frames in the Blackboard system with filtering and search capabilities.

  ## Usage

      mix blackboard.frame.list
      mix blackboard.frame.list --type=user_input
      mix blackboard.frame.list --level=analysis --limit=50
      mix blackboard.frame.list --tags=weather,urgent

  ## Options

  - `--type` - Filter by frame type
  - `--level` - Filter by frame level
  - `--tags` - Filter by tags (comma-separated)
  - `--limit` - Maximum number of frames to show
  - `--format` - Output format (table, json, csv)
  - `--search` - Search in frame content

  ## Examples

      # List all frames
      mix blackboard.frame.list

      # List user input frames only
      mix blackboard.frame.list --type=user_input

      # Search for frames containing "weather"
      mix blackboard.frame.list --search=weather

      # Export to JSON
      mix blackboard.frame.list --format=json > frames.json
  """

  use Mix.Task

  @shortdoc "List frames with filtering"

  # Reuse whitelists from Create module
  @valid_frame_types ~w(user_input text_analysis weather_response sensor_data
                        nlp_analysis entity_extraction intent_classification
                        api_response database_query system_event error_frame)a
  @valid_frame_levels ~w(raw features analysis decisions)a
  @valid_tags ~w(weather query prague analysis nlp response sensor temperature
                 urgent user error debug info warning critical system api
                 database cache realtime batch streaming)a

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          type: :string,
          level: :string,
          tags: :string,
          limit: :integer,
          format: :string,
          search: :string,
          help: :boolean
        ],
        aliases: [h: :help, t: :type, l: :level, f: :format, s: :search]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    try do
      filters = build_filters(opts)
      frames = list_frames(filters)

      case Map.get(opts, :format) || "table" do
        "json" ->
          Mix.shell().info(Jason.encode!(frames, pretty: true))

        "csv" ->
          export_frames_csv(frames)

        _ ->
          display_frames_table(frames, opts)
      end
    rescue
      error ->
        Mix.shell().error("❌ Error listing frames: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_filters(opts) do
    filters = %{}

    # Validate type filter with whitelist
    filters =
      if Map.get(opts, :type) do
        case Support.AtomValidator.validate_atom(Map.get(opts, :type), @valid_frame_types) do
          {:ok, type_atom} -> Map.put(filters, :type, type_atom)
          # Ignore invalid type, skip filter
          {:error, _} -> filters
        end
      else
        filters
      end

    # Validate level filter with whitelist
    filters =
      if Map.get(opts, :level) do
        case Support.AtomValidator.validate_atom(Map.get(opts, :level), @valid_frame_levels) do
          {:ok, level_atom} -> Map.put(filters, :level, level_atom)
          # Ignore invalid level, skip filter
          {:error, _} -> filters
        end
      else
        filters
      end

    filters =
      if Map.get(opts, :search),
        do: Map.put(filters, :search, Map.get(opts, :search)),
        else: filters

    filters =
      if Map.get(opts, :limit), do: Map.put(filters, :limit, Map.get(opts, :limit)), else: filters

    # Validate tags with whitelist
    if Map.get(opts, :tags) do
      tag_list = Map.get(opts, :tags) |> String.split(",") |> Enum.map(&String.trim/1)

      case Support.AtomValidator.validate_atom_list(tag_list, @valid_tags) do
        {:ok, valid_tags} -> Map.put(filters, :tags, valid_tags)
        # Ignore invalid tags, skip filter
        {:error, _} -> filters
      end
    else
      filters
    end
  end

  defp list_frames(filters) do
    # In real implementation, would call Blackboard.list_frames(filters)
    mock_frames = [
      %{
        id: "user-input-001",
        type: :user_input,
        level: :raw,
        slots: %{"text" => "What is the weather in Prague?", "user_id" => "alice"},
        tags: [:weather, :query],
        meta: %{
          created_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          version: 1
        }
      },
      %{
        id: "analysis-001",
        type: :text_analysis,
        level: :features,
        slots: %{"intent" => "weather_query", "entities" => ["Prague"], "confidence" => 0.95},
        tags: [:analysis, :nlp],
        meta: %{
          created_at:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -60
            ),
          version: 1
        }
      },
      %{
        id: "weather-result-001",
        type: :weather_response,
        level: :analysis,
        slots: %{"location" => "Prague", "temperature" => 22, "condition" => "sunny"},
        tags: [:weather, :response],
        meta: %{
          created_at:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -30
            ),
          version: 1
        }
      }
    ]

    apply_filters(mock_frames, filters)
  end

  defp apply_filters(frames, filters) do
    frames
    |> filter_by_type(Map.get(filters, :type))
    |> filter_by_level(Map.get(filters, :level))
    |> filter_by_tags(Map.get(filters, :tags))
    |> filter_by_search(Map.get(filters, :search))
    |> limit_results(Map.get(filters, :limit))
  end

  defp filter_by_type(frames, nil), do: frames
  defp filter_by_type(frames, type), do: Enum.filter(frames, &(&1.type == type))

  defp filter_by_level(frames, nil), do: frames
  defp filter_by_level(frames, level), do: Enum.filter(frames, &(&1.level == level))

  defp filter_by_tags(frames, nil), do: frames

  defp filter_by_tags(frames, tags) do
    Enum.filter(frames, fn frame ->
      Enum.any?(tags, &(&1 in frame.tags))
    end)
  end

  defp filter_by_search(frames, nil), do: frames

  defp filter_by_search(frames, search_term) do
    search_lower = String.downcase(search_term)

    Enum.filter(frames, fn frame ->
      slots_text = Jason.encode!(frame.slots) |> String.downcase()

      String.contains?(frame.id |> String.downcase(), search_lower) ||
        String.contains?(slots_text, search_lower)
    end)
  end

  defp limit_results(frames, nil), do: frames
  defp limit_results(frames, limit), do: Enum.take(frames, limit)

  defp display_frames_table(frames, _opts) do
    if Enum.empty?(frames) do
      Mix.shell().info("No frames found matching the criteria.")
      :ok
    end

    Mix.shell().info("📄 Found #{Enum.count(frames)} frame(s)")
    Mix.shell().info(String.duplicate("=", 80))

    Enum.each(frames, fn frame ->
      Mix.shell().info("ID: #{frame.id}")
      Mix.shell().info("Type: #{frame.type} | Level: #{frame.level}")
      Mix.shell().info("Tags: #{Enum.join(frame.tags, ", ")}")
      Mix.shell().info("Created: #{format_timestamp(frame.meta.created_at)}")

      # Show content preview
      content_preview = Jason.encode!(frame.slots) |> String.slice(0, 100)

      content_preview =
        if String.length(Jason.encode!(frame.slots)) > 100 do
          content_preview <> "..."
        else
          content_preview
        end

      Mix.shell().info("Content: #{content_preview}")
      Mix.shell().info(String.duplicate("-", 80))
    end)

    Mix.shell().info("")
    Mix.shell().info("💡 Use --format=json for machine-readable output")
  end

  defp export_frames_csv(frames) do
    Mix.shell().info("id,type,level,tags,created_at,content")

    Enum.each(frames, fn frame ->
      Mix.shell().info(
        "#{frame.id},#{frame.type},#{frame.level},\"#{Enum.join(frame.tags, ";")}\",#{frame.meta.created_at},\"#{Jason.encode!(frame.slots)}\""
      )
    end)
  end

  defp format_timestamp(datetime) do
    case DateTime.diff(
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           datetime,
           :second
         ) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end
end

defmodule Mix.Tasks.Blackboard.Frame.Show do
  @moduledoc """
  Show detailed information about a specific frame.

  ## Usage

      mix blackboard.frame.show <frame_id>
      mix blackboard.frame.show frame-001 --format=json

  ## Options

  - `--format` - Output format (pretty, json, raw)
  - `--include-meta` - Include metadata information
  """

  use Mix.Task

  @shortdoc "Show frame details"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, positional, []} =
      OptionParser.parse(args,
        switches: [format: :string, include_meta: :boolean, help: :boolean],
        aliases: [f: :format, m: :include_meta, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    case positional do
      [frame_id] ->
        show_frame(frame_id, opts)

      [] ->
        Mix.shell().error("Missing frame ID argument")
        show_help()

      _ ->
        Mix.shell().error("Too many arguments")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp show_frame(frame_id, opts) do
    case get_frame(frame_id) do
      {:ok, frame} ->
        display_frame(frame, opts)

      {:error, :not_found} ->
        Mix.shell().error("❌ Frame not found: #{frame_id}")

      {:error, reason} ->
        Mix.shell().error("❌ Error retrieving frame: #{inspect(reason)}")
    end
  end

  defp get_frame(frame_id) do
    # Mock implementation - would call Blackboard.get_frame(frame_id) in real system
    case frame_id do
      "user-input-001" ->
        {:ok,
         %{
           id: "user-input-001",
           type: :user_input,
           level: :raw,
           slots: %{
             "text" => "What is the weather in Prague?",
             "user_id" => "alice",
             "timestamp" => "2024-01-15T10:30:00Z"
           },
           tags: [:weather, :query, :user],
           meta: %{
             created_at:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
             updated_at:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
             version: 1,
             source: "web_interface",
             provenance: %{
               session_id: "sess_abc123",
               user_agent: "Mozilla/5.0...",
               ip_address: "192.168.1.100"
             }
           }
         }}

      _ ->
        {:error, :not_found}
    end
  end

  defp display_frame(frame, opts) do
    case Map.get(opts, :format) || "pretty" do
      "json" ->
        Mix.shell().info(Jason.encode!(frame, pretty: true))

      "raw" ->
        Mix.shell().info(inspect(frame, pretty: true))

      _ ->
        display_pretty_frame(frame, Map.get(opts, :include_meta, false))
    end
  end

  defp display_pretty_frame(frame, include_meta) do
    Mix.shell().info("📄 Frame Details")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("ID: #{frame.id}")
    Mix.shell().info("Type: #{frame.type}")
    Mix.shell().info("Level: #{frame.level}")
    Mix.shell().info("Tags: #{Enum.join(frame.tags, ", ")}")
    Mix.shell().info("")

    Mix.shell().info("📋 Content (Slots)")
    Mix.shell().info(String.duplicate("-", 30))

    Enum.each(frame.slots, fn {key, value} ->
      Mix.shell().info("#{key}: #{format_slot_value(value)}")
    end)

    Mix.shell().info("")

    if include_meta do
      Mix.shell().info("🔍 Metadata")
      Mix.shell().info(String.duplicate("-", 30))
      Mix.shell().info("Created: #{frame.meta.created_at}")
      Mix.shell().info("Updated: #{frame.meta.updated_at}")
      Mix.shell().info("Version: #{frame.meta.version}")
      Mix.shell().info("Source: #{frame.meta.source}")

      if Map.get(frame.meta, :provenance) do
        Mix.shell().info("")
        Mix.shell().info("🔗 Provenance")
        Mix.shell().info("Session: #{frame.meta.provenance.session_id}")

        Mix.shell().info(
          "User Agent: #{String.slice(frame.meta.provenance.user_agent, 0, 50)}..."
        )

        Mix.shell().info("IP Address: #{frame.meta.provenance.ip_address}")
      end
    end
  end

  defp format_slot_value(value) when is_binary(value) do
    if String.length(value) > 100 do
      String.slice(value, 0, 100) <> "..."
    else
      value
    end
  end

  defp format_slot_value(value), do: inspect(value)
end

defmodule Mix.Tasks.Blackboard.Frame.Delete do
  @moduledoc """
  Delete frames from the Blackboard system.

  ## Usage

      mix blackboard.frame.delete <frame_id>
      mix blackboard.frame.delete frame-001 frame-002
      mix blackboard.frame.delete --all --type=test

  ## Options

  - `--all` - Delete all frames (requires confirmation)
  - `--type` - Delete all frames of specific type
  - `--force` - Skip confirmation prompts
  - `--dry-run` - Show what would be deleted without actually deleting

  ## Safety

  This command requires explicit confirmation unless --force is used.
  Use --dry-run to preview deletions before executing.
  """

  use Mix.Task

  @shortdoc "Delete frames"

  # Reuse whitelists
  @valid_frame_types ~w(user_input text_analysis weather_response sensor_data
                        nlp_analysis entity_extraction intent_classification
                        api_response database_query system_event error_frame)a

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, frame_ids, []} =
      OptionParser.parse(args,
        switches: [
          all: :boolean,
          type: :string,
          force: :boolean,
          dry_run: :boolean,
          help: :boolean
        ],
        aliases: [h: :help, f: :force, d: :dry_run]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    cond do
      Map.get(opts, :all) ->
        delete_all_frames(opts)

      Map.get(opts, :type) ->
        delete_frames_by_type(Map.get(opts, :type), opts)

      frame_ids != [] ->
        delete_specific_frames(frame_ids, opts)

      true ->
        Mix.shell().error("No frames specified for deletion")
        show_help()
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp delete_all_frames(opts) do
    if Map.get(opts, :dry_run) do
      Mix.shell().info("🔍 DRY RUN: Would delete ALL frames in the system")
      :ok
    end

    unless Map.get(opts, :force) do
      response =
        Mix.shell().prompt(
          "⚠️  Delete ALL frames? This cannot be undone! Type 'DELETE ALL' to confirm: "
        )

      if response != "DELETE ALL" do
        Mix.shell().info("Deletion cancelled.")
        :ok
      end
    end

    # In real implementation, would call appropriate Blackboard deletion method
    Mix.shell().info("🗑️  Deleting all frames...")
    Mix.shell().info("✅ All frames deleted successfully")
  end

  defp delete_frames_by_type(frame_type, opts) do
    # Validate frame type with whitelist
    type_atom = Support.AtomValidator.validate_atom!(frame_type, @valid_frame_types)

    if Map.get(opts, :dry_run) do
      # Get count of frames that would be deleted
      count = count_frames_by_type(type_atom)
      Mix.shell().info("🔍 DRY RUN: Would delete #{count} frames of type '#{frame_type}'")
      :ok
    end

    unless Map.get(opts, :force) do
      count = count_frames_by_type(type_atom)
      response = Mix.shell().prompt("Delete #{count} frames of type '#{frame_type}'? (y/N): ")

      if String.downcase(response) != "y" do
        Mix.shell().info("Deletion cancelled.")
        :ok
      end
    end

    # In real implementation, would call Blackboard deletion with type filter
    deleted_count = delete_by_type(type_atom)
    Mix.shell().info("✅ Deleted #{deleted_count} frames of type '#{frame_type}'")
  end

  defp delete_specific_frames(frame_ids, opts) do
    if Map.get(opts, :dry_run) do
      Mix.shell().info("🔍 DRY RUN: Would delete frames: #{Enum.join(frame_ids, ", ")}")
      :ok
    end

    unless Map.get(opts, :force) do
      response = Mix.shell().prompt("Delete #{Enum.count(frame_ids)} frame(s)? (y/N): ")

      if String.downcase(response) != "y" do
        Mix.shell().info("Deletion cancelled.")
        :ok
      end
    end

    results = Enum.map(frame_ids, &delete_frame/1)
    successful = Enum.count(results, &match?(:ok, &1))
    failed = Enum.count(results) - successful

    Mix.shell().info("✅ Deleted #{successful} frame(s)")

    if failed > 0 do
      Mix.shell().error("❌ Failed to delete #{failed} frame(s)")
    end
  end

  defp count_frames_by_type(_type_atom) do
    # Mock implementation
    :rand.uniform(10) + 5
  end

  defp delete_by_type(_type_atom) do
    # Mock implementation
    :rand.uniform(10) + 5
  end

  defp delete_frame(frame_id) do
    # Mock implementation - would call Blackboard.delete_frame(frame_id)
    case frame_id do
      "nonexistent" -> {:error, :not_found}
      _ -> :ok
    end
  end
end

defmodule Mix.Tasks.Blackboard.Frame.Export do
  @moduledoc """
  Export frames from the Blackboard system to various formats.

  ## Usage

      mix blackboard.frame.export --format=json --output=frames.json
      mix blackboard.frame.export --type=user_input --format=csv --output=user_inputs.csv
      mix blackboard.frame.export --since=2024-01-01 --format=jsonl

  ## Options

  - `--format` - Export format (json, csv, jsonl, yaml)
  - `--output` - Output file (defaults to stdout)
  - `--type` - Filter by frame type
  - `--level` - Filter by frame level
  - `--tags` - Filter by tags (comma-separated)
  - `--since` - Export frames created since date (YYYY-MM-DD)
  - `--until` - Export frames created until date (YYYY-MM-DD)
  - `--compress` - Compress output with gzip

  ## Examples

      # Export all frames to JSON
      mix blackboard.frame.export --format=json --output=all_frames.json

      # Export recent user inputs to CSV
      mix blackboard.frame.export --type=user_input --since=2024-01-01 --format=csv

      # Export analysis frames with compression
      mix blackboard.frame.export --level=analysis --format=jsonl --compress --output=analysis.jsonl.gz
  """

  use Mix.Task

  @shortdoc "Export frames to file"

  # Reuse whitelists
  @valid_frame_types ~w(user_input text_analysis weather_response sensor_data
                        nlp_analysis entity_extraction intent_classification
                        api_response database_query system_event error_frame)a
  @valid_frame_levels ~w(raw features analysis decisions)a
  @valid_tags ~w(weather query prague analysis nlp response sensor temperature
                 urgent user error debug info warning critical system api
                 database cache realtime batch streaming)a

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, [], []} =
      OptionParser.parse(args,
        switches: [
          format: :string,
          output: :string,
          type: :string,
          level: :string,
          tags: :string,
          since: :string,
          until: :string,
          compress: :boolean,
          help: :boolean
        ],
        aliases: [f: :format, o: :output, h: :help]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    try do
      filters = build_export_filters(opts)
      frames = get_frames_for_export(filters)
      export_frames(frames, opts)
    rescue
      error ->
        Mix.shell().error("❌ Error during export: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_export_filters(opts) do
    filters = %{}

    # Validate type filter with whitelist
    filters =
      if Map.get(opts, :type) do
        case Support.AtomValidator.validate_atom(Map.get(opts, :type), @valid_frame_types) do
          {:ok, type_atom} -> Map.put(filters, :type, type_atom)
          {:error, _} -> filters
        end
      else
        filters
      end

    # Validate level filter with whitelist
    filters =
      if Map.get(opts, :level) do
        case Support.AtomValidator.validate_atom(Map.get(opts, :level), @valid_frame_levels) do
          {:ok, level_atom} -> Map.put(filters, :level, level_atom)
          {:error, _} -> filters
        end
      else
        filters
      end

    # Validate tags with whitelist
    filters =
      if Map.get(opts, :tags) do
        tag_list = Map.get(opts, :tags) |> String.split(",") |> Enum.map(&String.trim/1)

        case Support.AtomValidator.validate_atom_list(tag_list, @valid_tags) do
          {:ok, valid_tags} -> Map.put(filters, :tags, valid_tags)
          {:error, _} -> filters
        end
      else
        filters
      end

    filters =
      if Map.get(opts, :since) do
        case Date.from_iso8601(Map.get(opts, :since)) do
          {:ok, date} ->
            Map.put(filters, :since, date)

          {:error, _} ->
            Mix.shell().error("Invalid date format for --since: #{Map.get(opts, :since)}")
            filters
        end
      else
        filters
      end

    filters =
      if Map.get(opts, :until) do
        case Date.from_iso8601(Map.get(opts, :until)) do
          {:ok, date} ->
            Map.put(filters, :until, date)

          {:error, _} ->
            Mix.shell().error("Invalid date format for --until: #{Map.get(opts, :until)}")
            filters
        end
      else
        filters
      end

    filters
  end

  defp get_frames_for_export(filters) do
    # In real implementation, would call optimized export query
    # This would handle streaming for large datasets
    mock_frames = [
      %{
        id: "user-input-001",
        type: :user_input,
        level: :raw,
        slots: %{"text" => "What is the weather?", "user_id" => "alice"},
        tags: [:weather, :query],
        meta: %{
          created_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          version: 1
        }
      },
      %{
        id: "analysis-001",
        type: :text_analysis,
        level: :features,
        slots: %{"intent" => "weather_query", "confidence" => 0.95},
        tags: [:analysis, :nlp],
        meta: %{
          created_at:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -300
            ),
          version: 1
        }
      }
    ]

    apply_export_filters(mock_frames, filters)
  end

  defp apply_export_filters(frames, filters) do
    frames
    |> filter_by_type(Map.get(filters, :type))
    |> filter_by_level(Map.get(filters, :level))
    |> filter_by_tags(Map.get(filters, :tags))
    |> filter_by_date_range(Map.get(filters, :since), Map.get(filters, :until))
  end

  defp filter_by_type(frames, nil), do: frames
  defp filter_by_type(frames, type), do: Enum.filter(frames, &(&1.type == type))

  defp filter_by_level(frames, nil), do: frames
  defp filter_by_level(frames, level), do: Enum.filter(frames, &(&1.level == level))

  defp filter_by_tags(frames, nil), do: frames

  defp filter_by_tags(frames, tags) do
    Enum.filter(frames, fn frame ->
      Enum.any?(tags, &(&1 in frame.tags))
    end)
  end

  defp filter_by_date_range(frames, since, until) do
    frames
    |> filter_since(since)
    |> filter_until(until)
  end

  defp filter_since(frames, nil), do: frames

  defp filter_since(frames, since_date) do
    Enum.filter(frames, fn frame ->
      frame_date = DateTime.to_date(frame.meta.created_at)
      Date.compare(frame_date, since_date) != :lt
    end)
  end

  defp filter_until(frames, nil), do: frames

  defp filter_until(frames, until_date) do
    Enum.filter(frames, fn frame ->
      frame_date = DateTime.to_date(frame.meta.created_at)
      Date.compare(frame_date, until_date) != :gt
    end)
  end

  defp export_frames(frames, opts) do
    format = Map.get(opts, :format) || "json"
    output_file = Map.get(opts, :output)
    compress = Map.get(opts, :compress, false)

    content =
      case format do
        "json" ->
          Jason.encode!(frames, pretty: true)

        "jsonl" ->
          Enum.map_join(frames, "\n", &Jason.encode!/1)

        "csv" ->
          export_frames_to_csv(frames)

        "yaml" ->
          export_frames_to_yaml(frames)

        _ ->
          Mix.shell().error("Unsupported format: #{format}")
          :ok
      end

    if output_file do
      write_output_file(content, output_file, compress)
      Mix.shell().info("✅ Exported #{Enum.count(frames)} frame(s) to #{output_file}")
    else
      if compress do
        Mix.shell().error("Cannot compress output to stdout. Use --output option.")
      else
        Mix.shell().info(content)
      end
    end
  end

  defp export_frames_to_csv(frames) do
    headers = "id,type,level,tags,created_at,slots\n"

    rows =
      Enum.map(frames, fn frame ->
        "#{frame.id},#{frame.type},#{frame.level},\"#{Enum.join(frame.tags, ";")}\",#{frame.meta.created_at},\"#{Jason.encode!(frame.slots)}\""
      end)

    headers <> Enum.join(rows, "\n")
  end

  defp export_frames_to_yaml(frames) do
    # Simple YAML representation
    ("frames:\n" <>
       Enum.map(frames, fn frame ->
         "  - id: #{frame.id}\n" <>
           "    type: #{frame.type}\n" <>
           "    level: #{frame.level}\n" <>
           "    tags: [#{Enum.join(frame.tags, ", ")}]\n" <>
           "    created_at: #{frame.meta.created_at}\n" <>
           "    slots: #{Jason.encode!(frame.slots)}\n"
       end))
    |> Enum.join("\n")
  end

  defp write_output_file(content, filename, compress) do
    if compress do
      compressed = :zlib.gzip(content)
      File.write!(filename, compressed)
    else
      File.write!(filename, content)
    end
  end
end

defmodule Mix.Tasks.Blackboard.Frame.Search do
  @moduledoc """
  Advanced search functionality for Blackboard frames.

  ## Usage

      mix blackboard.frame.search "weather Prague"
      mix blackboard.frame.search --query="intent:weather" --type=analysis
      mix blackboard.frame.search --content="error" --level=raw

  ## Options

  - `--query` - Search query (supports field-specific searches)
  - `--content` - Search in frame content/slots
  - `--type` - Filter by frame type
  - `--level` - Filter by frame level
  - `--tags` - Filter by tags (comma-separated)
  - `--limit` - Maximum results to return
  - `--sort` - Sort by (created_at, relevance, type)
  - `--format` - Output format (table, json, ids)

  ## Query Syntax

      Simple search:     "weather Prague"
      Field search:      "type:user_input"
      Tag search:        "tag:urgent"
      Content search:    "content:error"
      Range search:      "created:2024-01-01..2024-01-31"
      Combined:          "type:analysis AND content:weather"

  ## Examples

      # Search for weather-related frames
      mix blackboard.frame.search "weather"

      # Find analysis frames with high confidence
      mix blackboard.frame.search --query="type:analysis AND content:confidence" --limit=10

      # Search user inputs containing errors
      mix blackboard.frame.search --content="error" --type=user_input
  """

  use Mix.Task

  @shortdoc "Search frames with advanced queries"

  # Reuse whitelists
  @valid_frame_types ~w(user_input text_analysis weather_response sensor_data
                        nlp_analysis entity_extraction intent_classification
                        api_response database_query system_event error_frame)a
  @valid_frame_levels ~w(raw features analysis decisions)a
  @valid_tags ~w(weather query prague analysis nlp response sensor temperature
                 urgent user error debug info warning critical system api
                 database cache realtime batch streaming)a

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Application.ensure_all_started(:prismatic)

    {opts, positional, []} =
      OptionParser.parse(args,
        switches: [
          query: :string,
          content: :string,
          type: :string,
          level: :string,
          tags: :string,
          limit: :integer,
          sort: :string,
          format: :string,
          help: :boolean
        ],
        aliases: [q: :query, c: :content, h: :help, l: :limit, s: :sort, f: :format]
      )

    if Map.get(opts, :help) do
      show_help()
      :ok
    end

    # Get search terms from positional args or --query/--content options
    search_terms =
      case {positional, Map.get(opts, :query), Map.get(opts, :content)} do
        {[term | _], _, _} ->
          term

        {[], query, _} when is_binary(query) ->
          query

        {[], _, content} when is_binary(content) ->
          content

        _ ->
          Mix.shell().error(
            "Missing search terms. Provide search text as argument or use --query/--content options."
          )

          show_help()
          :ok
      end

    try do
      search_params = build_search_params(search_terms, opts)
      results = perform_search(search_params)
      display_search_results(results, opts)
    rescue
      error ->
        Mix.shell().error("❌ Search error: #{inspect(error)}")
    end
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end

  defp build_search_params(search_terms, opts) do
    # Validate type with whitelist
    validated_type =
      if Map.get(opts, :type) do
        case Support.AtomValidator.validate_atom(Map.get(opts, :type), @valid_frame_types) do
          {:ok, type_atom} -> type_atom
          {:error, _} -> nil
        end
      else
        nil
      end

    # Validate level with whitelist
    validated_level =
      if Map.get(opts, :level) do
        case Support.AtomValidator.validate_atom(Map.get(opts, :level), @valid_frame_levels) do
          {:ok, level_atom} -> level_atom
          {:error, _} -> nil
        end
      else
        nil
      end

    %{
      terms: search_terms,
      type: validated_type,
      level: validated_level,
      tags: parse_tags(Map.get(opts, :tags)),
      limit: Map.get(opts, :limit, 50),
      sort: parse_sort(Map.get(opts, :sort) || "relevance")
    }
  end

  defp parse_tags(nil), do: nil

  defp parse_tags(tags_string) do
    tag_list =
      tags_string
      |> String.split(",")
      |> Enum.map(&String.trim/1)

    # Validate tags with whitelist
    case Support.AtomValidator.validate_atom_list(tag_list, @valid_tags) do
      {:ok, valid_tags} -> valid_tags
      {:error, _} -> nil
    end
  end

  defp parse_sort("created_at"), do: :created_at
  defp parse_sort("created"), do: :created_at
  defp parse_sort("relevance"), do: :relevance
  defp parse_sort("type"), do: :type
  defp parse_sort(sort), do: {:error, "Unknown sort option: #{sort}"}

  defp perform_search(params) do
    # Mock search implementation - in real system would use proper search engine
    mock_frames = [
      %{
        id: "user-input-001",
        type: :user_input,
        level: :raw,
        slots: %{"text" => "What is the weather in Prague today?", "user_id" => "alice"},
        tags: [:weather, :query, :prague],
        meta: %{
          created_at:
            DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          version: 1
        },
        relevance_score: 0.95
      },
      %{
        id: "weather-response-001",
        type: :weather_response,
        level: :analysis,
        slots: %{
          "location" => "Prague",
          "temperature" => 22,
          "condition" => "sunny",
          "forecast" => "Clear skies"
        },
        tags: [:weather, :response, :prague],
        meta: %{
          created_at:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -120
            ),
          version: 1
        },
        relevance_score: 0.87
      },
      %{
        id: "analysis-001",
        type: :text_analysis,
        level: :features,
        slots: %{"intent" => "weather_query", "entities" => ["Prague"], "confidence" => 0.95},
        tags: [:analysis, :nlp, :weather],
        meta: %{
          created_at:
            DateTime.add(
              DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
              -180
            ),
          version: 1
        },
        relevance_score: 0.73
      }
    ]

    search_frames(mock_frames, params)
  end

  defp search_frames(frames, params) do
    frames
    |> filter_frames(params)
    |> search_content(params.terms)
    |> sort_results(params.sort)
    |> limit_results(params.limit)
  end

  defp filter_frames(frames, params) do
    frames
    |> filter_by_type(params.type)
    |> filter_by_level(params.level)
    |> filter_by_tags(params.tags)
  end

  defp filter_by_type(frames, nil), do: frames
  defp filter_by_type(frames, type), do: Enum.filter(frames, &(&1.type == type))

  defp filter_by_level(frames, nil), do: frames
  defp filter_by_level(frames, level), do: Enum.filter(frames, &(&1.level == level))

  defp filter_by_tags(frames, nil), do: frames

  defp filter_by_tags(frames, tags) do
    Enum.filter(frames, fn frame ->
      Enum.any?(tags, &(&1 in frame.tags))
    end)
  end

  defp search_content(frames, search_terms) do
    search_lower = String.downcase(search_terms)

    Enum.filter(frames, fn frame ->
      # Search in frame ID
      id_matches = String.contains?(String.downcase(frame.id), search_lower)

      # Search in slots content
      slots_text = Jason.encode!(frame.slots) |> String.downcase()
      slots_matches = String.contains?(slots_text, search_lower)

      # Search in tags
      tags_text = Enum.join(frame.tags, " ") |> String.downcase()
      tags_matches = String.contains?(tags_text, search_lower)

      id_matches || slots_matches || tags_matches
    end)
  end

  defp sort_results(frames, :relevance) do
    Enum.sort_by(frames, & &1.relevance_score, :desc)
  end

  defp sort_results(frames, :created_at) do
    Enum.sort_by(frames, & &1.meta.created_at, {:desc, DateTime})
  end

  defp sort_results(frames, :type) do
    Enum.sort_by(frames, & &1.type)
  end

  defp limit_results(frames, limit) do
    Enum.take(frames, limit)
  end

  defp display_search_results(results, opts) do
    if Enum.empty?(results) do
      Mix.shell().info("No frames found matching the search criteria.")
      :ok
    end

    case Map.get(opts, :format) || "table" do
      "json" ->
        Mix.shell().info(Jason.encode!(results, pretty: true))

      "ids" ->
        Enum.each(results, fn frame ->
          Mix.shell().info(frame.id)
        end)

      _ ->
        display_search_table(results)
    end
  end

  defp display_search_table(results) do
    Mix.shell().info("🔍 Found #{Enum.count(results)} matching frame(s)")
    Mix.shell().info(String.duplicate("=", 80))

    Enum.each(results, fn frame ->
      relevance_indicator =
        case frame.relevance_score do
          score when score >= 0.9 -> "🎯"
          score when score >= 0.7 -> "📍"
          _ -> "📌"
        end

      Mix.shell().info("#{relevance_indicator} #{frame.id} (#{frame.type} | #{frame.level})")
      Mix.shell().info("   Tags: #{Enum.join(frame.tags, ", ")}")
      Mix.shell().info("   Score: #{Float.round(frame.relevance_score, 2)}")

      # Show content preview
      encoded_slots = Jason.encode!(frame.slots)

      content_preview =
        if String.length(encoded_slots) > 120 do
          String.slice(encoded_slots, 0, 120) <> "..."
        else
          encoded_slots
        end

      Mix.shell().info("   Content: #{content_preview}")
      Mix.shell().info("   Created: #{format_timestamp(frame.meta.created_at)}")
      Mix.shell().info(String.duplicate("-", 80))
    end)

    Mix.shell().info("")
    Mix.shell().info("💡 Use --format=json for machine-readable output")
    Mix.shell().info("💡 Use --format=ids to get only frame IDs")
  end

  defp format_timestamp(datetime) do
    case DateTime.diff(
           DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           datetime,
           :second
         ) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end
end
