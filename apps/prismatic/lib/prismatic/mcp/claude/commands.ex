defmodule Prismatic.MCP.Claude.Commands do
  @moduledoc """
  MCP tools for .claude/commands registry integration.

  Provides programmatic access to all slash commands defined in
  `.claude/commands/**/*.md` files. Enables command discovery,
  inspection, and execution via MCP protocol.

  ## Features

  - Parse command markdown files for metadata extraction
  - Filter commands by category, search terms
  - Get detailed command specifications
  - Execute commands via existing exec infrastructure
  - Auto-refresh cache on file changes

  ## Categories

  - `intelligence` - OSINT and investigation commands
  - `development` - Development workflow commands
  - `integration` - Platform integration commands
  - `strategic` - Ultimate authority commands
  - `agent-discovery` - Intelligent agent discovery commands

  ## Examples

      iex> Commands.list(%{category: "intelligence"})
      {:ok, %{
        commands: [
          %{
            name: "/investigate",
            category: "intelligence",
            description: "Universal investigation command",
            file_path: ".claude/commands/investigate.md"
          }
        ],
        total: 10
      }}

      iex> Commands.get("/investigate")
      {:ok, %{
        name: "/investigate",
        description: "...",
        usage: "...",
        examples: [...],
        file_path: ".claude/commands/investigate.md"
      }}

      iex> Commands.execute(%{command: "/investigate", args: %{target: "example"}})
      {:ok, %{result: ..., execution_time_ms: 1234}}
  """

  require Logger

  @commands_path ".claude/commands"
  @cache_ttl :timer.minutes(5)

  # Category definitions
  @categories %{
    "intelligence" => [
      "investigate",
      "email-osint",
      "ghost-recon",
      "delta-force",
      "osint-engines"
    ],
    "development" => ["commit", "deploy", "health", "test", "perf-profile"],
    "integration" => ["connect", "livebook", "integrate", "migrate"],
    "strategic" => ["archer-supreme", "operation-order", "emergency"],
    "agent-discovery" => ["brainstorm", "code", "orchestrate", "svihadlo"]
  }

  @doc """
  List all commands with optional filtering.

  ## Parameters

  - `category` - Filter by category (intelligence, development, integration, strategic, agent-discovery)
  - `search` - Search in command names and descriptions
  - `limit` - Maximum results to return (default: 100)

  ## Examples

      iex> list(%{category: "intelligence"})
      {:ok, %{commands: [...], total: 10}}

      iex> list(%{search: "osint"})
      {:ok, %{commands: [...], total: 5}}
  """
  @spec list(map()) :: {:ok, map()} | {:error, term()}
  def list(params \\ %{}) do
    try do
      commands =
        get_all_commands()
        |> filter_by_category(Map.get(params, :category))
        |> filter_by_search(Map.get(params, :search))
        |> limit_results(Map.get(params, :limit, 100))

      {:ok,
       %{
         commands: commands,
         total: length(commands)
       }}
    rescue
      error ->
        Logger.error("Failed to list commands: #{inspect(error)}")
        {:error, :list_failed}
    end
  end

  @doc """
  Get detailed command specification.

  ## Parameters

  - `command` - Command name (with or without leading /)

  ## Examples

      iex> get("/investigate")
      {:ok, %{name: "/investigate", description: "...", ...}}

      iex> get("investigate")
      {:ok, %{name: "/investigate", description: "...", ...}}
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(command_name) do
    command = normalize_command_name(command_name)

    case find_command_file(command) do
      {:ok, file_path} ->
        parse_command_file(file_path)

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Execute a command via MCP (delegates to existing exec infrastructure).

  ## Parameters

  - `command` - Command name (e.g., "/investigate")
  - `args` - Command arguments (map)
  - `timeout_ms` - Execution timeout (default: 30000)

  ## Examples

      iex> execute(%{command: "/investigate", args: %{target: "example"}})
      {:ok, %{result: ..., execution_time_ms: 1234}}
  """
  @spec execute(map()) :: {:ok, map()} | {:error, term()}
  def execute(%{command: command} = params) do
    normalized_command = normalize_command_name(command)
    args = Map.get(params, :args, %{})
    timeout_ms = Map.get(params, :timeout_ms, 30_000)

    # Validate command exists
    case get(normalized_command) do
      {:ok, _command_spec} ->
        # Execute via MCP exec infrastructure
        execute_via_mcp(normalized_command, args, timeout_ms)

      {:error, :not_found} ->
        {:error, {:command_not_found, command}}
    end
  end

  # Execute command via MCP exec.run tool
  defp execute_via_mcp(command, args, timeout_ms) do
    try do
      Logger.info("Executing command via MCP", command: command, args: args)

      # Execute via MCP Exec.Server
      case Prismatic.MCP.Exec.Server.execute(
             "exec.run",
             %{
               command: command,
               args: args,
               timeout_ms: timeout_ms
             },
             timeout: timeout_ms + 5_000
           ) do
        {:ok, result} ->
          Logger.info("Command executed successfully", command: command, result: result)
          {:ok, result}

        {:error, reason} = error ->
          Logger.error("Command execution failed", command: command, reason: reason)
          error
      end
    rescue
      e in [RuntimeError, FunctionClauseError, ArgumentError] ->
        Logger.error("Command execution exception",
          command: command,
          exception: Exception.message(e)
        )

        {:error, {:execution_exception, Exception.message(e)}}
    catch
      :exit, reason ->
        Logger.error("Command execution exit", command: command, reason: reason)
        {:error, {:execution_exit, reason}}
    end
  end

  @doc """
  Warm cache by loading all command metadata.
  Called on application startup.
  """
  @spec warm_cache() :: :ok
  def warm_cache do
    Logger.info("Warming .claude commands cache...")
    start_time = System.monotonic_time()

    commands = get_all_commands()

    duration = System.monotonic_time() - start_time
    duration_ms = System.convert_time_unit(duration, :native, :millisecond)

    Logger.info("Loaded #{length(commands)} commands in #{duration_ms}ms")
    :ok
  end

  @doc """
  Get command categories with counts.

  ## Examples

      iex> get_categories()
      %{
        "intelligence" => 10,
        "development" => 8,
        "integration" => 5,
        "strategic" => 3,
        "agent-discovery" => 4
      }
  """
  @spec get_categories() :: map()
  def get_categories do
    commands = get_all_commands()

    Enum.reduce(@categories, %{}, fn {category, _commands}, acc ->
      count = Enum.count(commands, fn cmd -> cmd.category == category end)
      Map.put(acc, category, count)
    end)
  end

  # Private functions

  defp get_all_commands do
    ensure_cache_table()

    case :ets.lookup(:mcp_claude_cache, :commands) do
      [{:commands, commands, cached_at}] ->
        if System.monotonic_time(:millisecond) - cached_at < @cache_ttl do
          commands
        else
          load_and_cache_commands()
        end

      [] ->
        load_and_cache_commands()
    end
  end

  defp ensure_cache_table do
    case :ets.whereis(:mcp_claude_cache) do
      :undefined -> :ets.new(:mcp_claude_cache, [:set, :public, :named_table])
      _ref -> :ok
    end
  rescue
    ArgumentError -> :ok
  end

  defp load_and_cache_commands do
    commands = scan_command_files()
    cached_at = System.monotonic_time(:millisecond)

    :ets.insert(:mcp_claude_cache, {:commands, commands, cached_at})

    commands
  end

  defp scan_command_files do
    # Use GitTrees for O(1) indexed lookup instead of O(n) filesystem traversal
    {:ok, files} = PrismaticCore.GitTrees.list_files(@commands_path, extension: ".md")

    Logger.info("Loading #{length(files)} command files from #{@commands_path}")

    files
    |> Enum.map(&extract_command_metadata/1)
    |> Enum.reject(&is_nil/1)
  rescue
    _error ->
      Logger.warning("GitTrees failed to load commands, falling back to filesystem scan")
      fallback_scan_command_files()
  end

  defp fallback_scan_command_files do
    case File.ls(@commands_path) do
      {:ok, entries} ->
        command_files =
          entries
          |> Enum.filter(&String.ends_with?(&1, ".md"))
          |> Enum.map(&Path.join(@commands_path, &1))
          |> scan_directories_recursive()

        Logger.info("Fallback scan loaded #{length(command_files)} command files")

        command_files
        |> Enum.map(&extract_command_metadata/1)
        |> Enum.reject(&is_nil/1)

      {:error, :enoent} ->
        Logger.warning(
          "Commands directory #{@commands_path} not found, creating empty command list"
        )

        []

      {:error, reason} ->
        Logger.error("Failed to scan commands directory #{@commands_path}: #{inspect(reason)}")
        []
    end
  end

  defp scan_directories_recursive(paths) do
    paths
    |> Enum.flat_map(fn path ->
      case File.stat(path) do
        {:ok, %{type: :directory}} ->
          case File.ls(path) do
            {:ok, entries} ->
              entries
              |> Enum.map(&Path.join(path, &1))
              |> scan_directories_recursive()

            _ ->
              []
          end

        {:ok, %{type: :regular}} ->
          if String.ends_with?(path, ".md"), do: [path], else: []

        _ ->
          []
      end
    end)
  end

  defp extract_command_metadata(file_path) do
    try do
      content = File.read!(file_path)
      filename = Path.basename(file_path, ".md")
      command_name = "/" <> filename

      # Extract title from first H1
      title =
        case Regex.run(~r/^#\s+(.+)$/m, content) do
          [_, title] -> String.trim(title)
          _ -> filename
        end

      # Extract description from markdown
      description = extract_description(content)

      # Determine category
      category = determine_category(filename)

      %{
        name: command_name,
        filename: filename,
        title: title,
        description: description,
        category: category,
        file_path: file_path
      }
    rescue
      error ->
        Logger.warning("Failed to parse command file #{file_path}: #{inspect(error)}")
        nil
    end
  end

  defp extract_description(content) do
    # Extract first paragraph after title
    case Regex.run(~r/^#[^\n]+\n+(.+?)(?:\n\n|\n#)/s, content) do
      [_, desc] -> desc |> String.trim() |> String.slice(0, 200)
      _ -> ""
    end
  end

  defp determine_category(filename) do
    Enum.find_value(@categories, "other", fn {category, commands} ->
      if Enum.member?(commands, filename), do: category
    end)
  end

  defp filter_by_category(commands, nil), do: commands

  defp filter_by_category(commands, category) do
    Enum.filter(commands, fn cmd -> cmd.category == category end)
  end

  defp filter_by_search(commands, nil), do: commands

  defp filter_by_search(commands, search) do
    search_lower = String.downcase(search)

    Enum.filter(commands, fn cmd ->
      String.contains?(String.downcase(cmd.name), search_lower) ||
        String.contains?(String.downcase(cmd.description), search_lower) ||
        String.contains?(String.downcase(cmd.title), search_lower)
    end)
  end

  defp limit_results(commands, limit) do
    Enum.take(commands, limit)
  end

  defp normalize_command_name(name) do
    if String.starts_with?(name, "/") do
      name
    else
      "/" <> name
    end
  end

  defp find_command_file(command_name) do
    filename = String.trim_leading(command_name, "/") <> ".md"
    file_path = Path.join(@commands_path, filename)

    if File.exists?(file_path) do
      {:ok, file_path}
    else
      {:error, :not_found}
    end
  end

  defp parse_command_file(file_path) do
    try do
      content = File.read!(file_path)
      filename = Path.basename(file_path, ".md")
      command_name = "/" <> filename

      # Extract sections
      sections = extract_sections(content)

      {:ok,
       %{
         name: command_name,
         filename: filename,
         title: extract_title(content),
         description: extract_description(content),
         category: determine_category(filename),
         usage: sections["usage"] || sections["Usage"] || "",
         examples: extract_examples(content),
         features: extract_features(content),
         parameters: extract_parameters(content),
         file_path: file_path,
         raw_content: content
       }}
    rescue
      error ->
        Logger.error("Failed to parse command file #{file_path}: #{inspect(error)}")
        {:error, :parse_failed}
    end
  end

  defp extract_title(content) do
    case Regex.run(~r/^#\s+(.+)$/m, content) do
      [_, title] -> String.trim(title)
      _ -> ""
    end
  end

  defp extract_sections(content) do
    # Split by H2 headings
    sections = Regex.split(~r/^##\s+(.+)$/m, content, include_captures: true, trim: true)

    sections
    |> Enum.chunk_every(2)
    |> Enum.reduce(%{}, fn
      [heading, content], acc ->
        heading_text = String.trim(heading)
        Map.put(acc, heading_text, String.trim(content))

      [content], acc ->
        Map.put(acc, "_intro", String.trim(content))
    end)
  end

  defp extract_examples(content) do
    # Extract code blocks
    Regex.scan(~r/```(?:bash|elixir|javascript)?\n(.+?)```/s, content)
    |> Enum.map(fn [_, code] -> String.trim(code) end)
  end

  defp extract_features(content) do
    # Extract bullet points from Features section
    case Regex.run(~r/##\s+Features\s+(.+?)(?=\n##|\z)/s, content) do
      [_, features_text] ->
        Regex.scan(~r/^[-*]\s+(.+)$/m, features_text)
        |> Enum.map(fn [_, feature] -> String.trim(feature) end)

      _ ->
        []
    end
  end

  defp extract_parameters(content) do
    # Extract parameters from markdown tables or lists
    case Regex.run(~r/##\s+(?:Parameters|Arguments)\s+(.+?)(?=\n##|\z)/s, content) do
      [_, params_text] ->
        # Parse markdown table or list
        parse_parameters(params_text)

      _ ->
        []
    end
  end

  defp parse_parameters(text) do
    # Simple parameter extraction - can be enhanced
    Regex.scan(~r/^[-*]\s+`([^`]+)`\s*[-–]\s*(.+)$/m, text)
    |> Enum.map(fn [_, name, desc] ->
      %{name: String.trim(name), description: String.trim(desc)}
    end)
  end
end
