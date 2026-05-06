defmodule PrismaticMcp.Cooperation.Tools do
  @moduledoc """
  Implementation of MCP cooperation tools.

  Provides the three core tools for agent coordination:
  1. blackboard.write_event - Post to blackboard
  2. fs.dump - Write state dumps
  3. ui.note - Display notifications

  All tools enforce strict contract validation and provide comprehensive error handling.
  """

  require Logger

  alias PrismaticMcp.Cooperation.ToolContract
  alias Prismatic.Blackboard

  # Prismatic.Blackboard lives in the `prismatic` umbrella app, which depends
  # on `prismatic_mcp` (not the reverse) — so it isn't visible at compile
  # time here. The module IS loaded at runtime in the same BEAM. Suppress
  # the cross-umbrella undefined warning the same way other peer modules do
  # (see prismatic/lib/prismatic/health.ex:36 and friends).
  @compile {:no_warn_undefined, Prismatic.Blackboard}

  @dumps_dir Path.expand("~/.prismatic/logs/dumps")

  @doc """
  Executes a tool call with validation and error handling.

  ## Parameters

  - `tool_name` - Name of the tool to execute
  - `args` - Tool arguments

  ## Returns

  - `{:ok, result}` - Tool executed successfully
  - `{:error, reason}` - Tool execution failed

  ## Examples

      {:ok, event_id} = Tools.execute("blackboard.write_event", %{
        event_type: "agent.checkpoint",
        session_id: "coop_123",
        agent_id: "claude-1",
        payload: %{phase: "implementation", status: "complete"}
      })
  """
  @spec execute(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute(tool_name, args) do
    # Apply defaults
    args = ToolContract.apply_defaults(tool_name, args)

    # Validate
    case ToolContract.validate(tool_name, args) do
      :ok ->
        execute_validated_tool(tool_name, args)

      {:error, validation_errors} ->
        Logger.error("Tool validation failed for #{tool_name}: #{inspect(validation_errors)}")
        {:error, {:validation_failed, validation_errors}}
    end
  end

  @doc """
  Writes an event to the blackboard.

  ## Parameters

  - `args` - Event arguments (validated against schema)

  ## Returns

  - `{:ok, event_id}` - Event posted successfully
  - `{:error, reason}` - Failed to post event
  """
  @spec write_blackboard_event(map()) :: {:ok, String.t()} | {:error, term()}
  def write_blackboard_event(args) do
    event_id = generate_event_id(args.session_id, args.event_type)

    frame = %{
      id: event_id,
      type: :event,
      content: %{
        event_type: args.event_type,
        session_id: args.session_id,
        agent_id: args.agent_id,
        payload: args.payload,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: Map.get(args, :metadata, %{})
      },
      source: "mcp_cooperation_tool"
    }

    case Blackboard.post_frame(frame) do
      :ok ->
        Logger.info("Posted cooperation event to blackboard: #{event_id}")
        {:ok, event_id}

      {:error, reason} = error ->
        Logger.error("Failed to post blackboard event: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Writes a state dump to the filesystem.

  ## Parameters

  - `args` - Dump arguments (validated against schema)

  ## Returns

  - `{:ok, file_path}` - Dump written successfully
  - `{:error, reason}` - Failed to write dump
  """
  @spec write_dump(map()) :: {:ok, String.t()} | {:error, term()}
  def write_dump(args) do
    # Ensure dumps directory exists
    File.mkdir_p!(@dumps_dir)

    # Generate file path
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(:basic)
    filename = "#{args.session_id}_#{args.dump_id}_#{timestamp}.dump"
    file_path = Path.join(@dumps_dir, filename)

    # Prepare content with metadata
    dump_content = %{
      dump_id: args.dump_id,
      session_id: args.session_id,
      agent_id: args.agent_id,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      redacted_fields: Map.get(args, :redacted_fields, []),
      content: args.content
    }

    # Serialize
    serialized = Jason.encode!(dump_content, pretty: true)

    # Apply compression if requested
    final_content =
      case Map.get(args, :compression, "none") do
        "gzip" -> :zlib.gzip(serialized)
        "zstd" -> compress_zstd(serialized)
        _ -> serialized
      end

    # Write to file
    case File.write(file_path, final_content) do
      :ok ->
        Logger.info("Wrote cooperation dump: #{file_path}")
        {:ok, file_path}

      {:error, reason} = error ->
        Logger.error("Failed to write dump: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Displays a UI notification.

  ## Parameters

  - `args` - Notification arguments (validated against schema)

  ## Returns

  - `{:ok, note_id}` - Notification displayed successfully
  - `{:error, reason}` - Failed to display notification
  """
  @spec display_note(map()) :: {:ok, String.t()} | {:error, term()}
  def display_note(args) do
    note_id = generate_note_id(args.agent_id)

    # Broadcast via PubSub
    notification = %{
      id: note_id,
      message: args.message,
      severity: String.to_existing_atom(args.severity),
      agent_id: args.agent_id,
      session_id: Map.get(args, :session_id),
      dismissible: Map.get(args, :dismissible, true),
      timeout_ms: Map.get(args, :timeout_ms),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:cooperation:notifications",
      {:ui_note, notification}
    )

    Logger.info("Displayed UI note: #{note_id} - #{args.message}")
    {:ok, note_id}
  end

  @doc """
  Lists recent dumps for a session.

  ## Parameters

  - `session_id` - Session identifier
  - `limit` - Maximum number of dumps to return (default: 10)

  ## Returns

  - `{:ok, dumps}` - List of dump metadata
  - `{:error, reason}` - Failed to list dumps
  """
  @spec list_dumps(String.t(), non_neg_integer()) :: {:ok, [map()]} | {:error, term()}
  def list_dumps(session_id, limit \\ 10) do
    case File.ls(@dumps_dir) do
      {:ok, files} ->
        dumps =
          files
          |> Enum.filter(&String.starts_with?(&1, session_id))
          |> Enum.sort(:desc)
          |> Enum.take(limit)
          |> Enum.map(fn filename ->
            file_path = Path.join(@dumps_dir, filename)

            %{
              filename: filename,
              path: file_path,
              size: File.stat!(file_path).size,
              modified: File.stat!(file_path).mtime
            }
          end)

        {:ok, dumps}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Reads a specific dump file.

  ## Parameters

  - `dump_path` - Path to dump file

  ## Returns

  - `{:ok, dump_content}` - Dump content
  - `{:error, reason}` - Failed to read dump
  """
  @spec read_dump(String.t()) :: {:ok, map()} | {:error, term()}
  def read_dump(dump_path) do
    with {:ok, content} <- File.read(dump_path),
         {:ok, dump} <- Jason.decode(content, keys: :atoms) do
      {:ok, dump}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  ## Private Functions

  defp execute_validated_tool("blackboard.write_event", args) do
    write_blackboard_event(args)
  end

  defp execute_validated_tool("fs.dump", args) do
    write_dump(args)
  end

  defp execute_validated_tool("ui.note", args) do
    display_note(args)
  end

  defp execute_validated_tool(tool_name, _args) do
    {:error, {:unknown_tool, tool_name}}
  end

  defp generate_event_id(session_id, event_type) do
    suffix = :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
    "#{session_id}_#{event_type}_#{suffix}"
  end

  defp generate_note_id(agent_id) do
    suffix = :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
    "note_#{agent_id}_#{suffix}"
  end

  defp compress_zstd(data) do
    # For now, fall back to gzip if zstd not available
    # In production, use :ezstd or similar library
    Logger.warning("zstd compression requested but not available, using gzip")
    :zlib.gzip(data)
  end
end
