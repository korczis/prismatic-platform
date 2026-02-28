# Mix Task CLI Pattern

**Pattern Type**: Interface
**Complexity**: Intermediate
**Use Case**: Command-line interfaces for Mix tasks with rich output and multiple commands

## Problem

Mix tasks need comprehensive CLI interfaces with:
- Multiple subcommands and options
- Rich formatted output with colors
- JSON output for automation
- Proper error handling and help text
- Consistent user experience across commands

## Solution

Create a structured Mix task with subcommand routing, option parsing, and formatted output that provides both human-readable and machine-readable interfaces.

## Implementation Template

### Main Mix Task Structure

```elixir
defmodule Mix.Tasks.MySystem do
  @moduledoc """
  Mix tasks for interacting with MySystem.

  ## Available Commands

      mix my_system stats            # Show system statistics
      mix my_system list <type>      # List items by type
      mix my_system search <query>   # Search items
      mix my_system get <type> <id>  # Get specific item
      mix my_system reload           # Reload system data

  ## Examples

      mix my_system stats --json
      mix my_system list users --limit 10 --verbose
      mix my_system search "admin" --json
      mix my_system get user "john-doe" --verbose

  ## Options

      --limit N       # Limit results
      --verbose       # Show verbose output
      --json          # Output in JSON format
      --help          # Show help for command
  """

  use Mix.Task

  @shortdoc "Interact with MySystem"

  @impl Mix.Task
  def run(args) do
    # Ensure application is started for GenServer access
    Mix.Task.run("app.start")

    case parse_command(args) do
      {:ok, command, options} ->
        execute_command(command, options)

      {:error, reason} ->
        Mix.shell().error("❌ #{reason}")
        show_help()
    end
  end

  ## Command Parsing

  defp parse_command([]), do: {:error, "No command specified"}
  defp parse_command(["help" | _]), do: {:ok, :help, []}
  defp parse_command(["stats" | opts]), do: {:ok, :stats, parse_options(opts)}
  defp parse_command(["list", type | opts]), do: {:ok, {:list, type}, parse_options(opts)}
  defp parse_command(["search", query | opts]), do: {:ok, {:search, query}, parse_options(opts)}
  defp parse_command(["get", type, id | opts]), do: {:ok, {:get, type, id}, parse_options(opts)}
  defp parse_command(["reload" | opts]), do: {:ok, :reload, parse_options(opts)}
  defp parse_command([unknown | _]), do: {:error, "Unknown command: #{unknown}"}

  defp parse_options(args) do
    {parsed, remaining, _invalid} = OptionParser.parse(args,
      strict: [
        limit: :integer,
        verbose: :boolean,
        json: :boolean,
        help: :boolean
      ],
      aliases: [
        l: :limit,
        v: :verbose,
        j: :json,
        h: :help
      ]
    )

    %{
      options: parsed,
      remaining: remaining,
      limit: Keyword.get(parsed, :limit),
      verbose: Keyword.get(parsed, :verbose, false),
      json: Keyword.get(parsed, :json, false),
      help: Keyword.get(parsed, :help, false)
    }
  end

  ## Command Execution

  defp execute_command(command, options) do
    if options.help do
      show_command_help(command)
    else
      run_command(command, options)
    end
  end

  defp run_command(:help, _options), do: show_help()
  defp run_command(:stats, options), do: show_stats(options)
  defp run_command({:list, type}, options), do: list_items(type, options)
  defp run_command({:search, query}, options), do: search_items(query, options)
  defp run_command({:get, type, id}, options), do: get_item(type, id, options)
  defp run_command(:reload, options), do: reload_system(options)

  ## Command Implementations

  defp show_stats(options) do
    stats = MySystem.get_stats()

    if options.json do
      output_json(stats)
    else
      Mix.shell().info("📊 MySystem Statistics")
      Mix.shell().info(String.duplicate("=", 50))
      Mix.shell().info("Status: #{colorize_status(stats.status)}")
      Mix.shell().info("")
      Mix.shell().info("Item Counts:")
      Mix.shell().info("  Users:    #{stats.user_count}")
      Mix.shell().info("  Posts:    #{stats.post_count}")
      Mix.shell().info("  Comments: #{stats.comment_count}")
      Mix.shell().info("  ─────────────────")
      Mix.shell().info("  Total:    #{stats.total_items}")
      Mix.shell().info("")

      if options.verbose do
        Mix.shell().info("System Health:")
        health = MySystem.health_check()
        Mix.shell().info("  Database: #{if health.database, do: "✓ Connected", else: "✗ Disconnected"}")
        Mix.shell().info("  Cache:    #{if health.cache, do: "✓ Available", else: "✗ Unavailable"}")
        Mix.shell().info("  Memory:   #{format_bytes(stats.memory_usage)}")
      end
    end
  end

  defp list_items(type_str, options) do
    case parse_item_type(type_str) do
      {:ok, type} ->
        list_opts = build_list_options(options)
        items = MySystem.list_items(type, list_opts)

        if options.json do
          output_json(items)
        else
          display_item_list(type, items, options)
        end

      {:error, reason} ->
        Mix.shell().error("❌ #{reason}")
    end
  end

  defp search_items(query, options) do
    search_opts = build_search_options(options)
    results = MySystem.search(query, search_opts)

    if options.json do
      output_json(results)
    else
      Mix.shell().info("🔍 Search Results for \"#{query}\"")
      Mix.shell().info(String.duplicate("=", 50))

      if Enum.empty?(results) do
        Mix.shell().info("No items found matching \"#{query}\".")
      else
        grouped_results = Enum.group_by(results, & &1.type)

        for {type, items} <- grouped_results do
          Mix.shell().info("\n#{String.capitalize(to_string(type))}s (#{length(items)}):")

          for item <- items do
            Mix.shell().info("  • #{item.name} (#{item.id})")

            if options.verbose do
              Mix.shell().info("    Created: #{format_datetime(item.created_at)}")
              if item.description do
                Mix.shell().info("    Description: #{String.slice(item.description, 0, 80)}...")
              end
            end
          end
        end

        Mix.shell().info("\nTotal: #{length(results)} result#{if length(results) != 1, do: "s", else: ""}")
      end
    end
  end

  defp get_item(type_str, id, options) do
    case parse_item_type(type_str) do
      {:ok, type} ->
        case MySystem.get_item(type, id) do
          {:ok, item} ->
            if options.json do
              output_json(item)
            else
              display_item_details(item, options)
            end

          {:error, :not_found} ->
            Mix.shell().error("❌ #{String.capitalize(to_string(type))} '#{id}' not found.")
            suggest_similar_items(type, id)

          {:error, reason} ->
            Mix.shell().error("❌ Failed to get #{type}: #{inspect(reason)}")
        end

      {:error, reason} ->
        Mix.shell().error("❌ #{reason}")
    end
  end

  defp reload_system(options) do
    if options.verbose do
      Mix.shell().info("🔄 Reloading system...")
    end

    start_time = System.monotonic_time(:millisecond)

    case MySystem.reload() do
      :ok ->
        duration = System.monotonic_time(:millisecond) - start_time

        if options.json do
          output_json(%{status: "success", duration_ms: duration})
        else
          Mix.shell().info("✅ System reloaded successfully in #{duration}ms")

          if options.verbose do
            stats = MySystem.get_stats()
            Mix.shell().info("  Loaded #{stats.total_items} items")
          end
        end

      {:error, reason} ->
        Mix.shell().error("❌ Reload failed: #{inspect(reason)}")
    end
  end

  ## Helper Functions

  defp show_help do
    Mix.shell().info("""
    MySystem CLI - System management interface

    Usage:
        mix my_system <command> [options]

    Commands:
        stats                    Show system statistics
        list <type>              List items by type
        search <query>           Search items by content
        get <type> <id>          Get specific item details
        reload                   Reload system data

    Item Types:
        user, post, comment

    Options:
        --limit N, -l N         Limit number of results
        --verbose, -v           Show detailed output
        --json, -j              Output in JSON format
        --help, -h              Show help for specific command

    Examples:
        mix my_system stats --verbose
        mix my_system list user --limit 10
        mix my_system search "admin" --json
        mix my_system get user "john-doe"
        mix my_system reload
    """)
  end

  defp show_command_help(command) do
    case command do
      :stats ->
        Mix.shell().info("""
        mix my_system stats - Show system statistics

        Shows overview of system state including item counts,
        status information, and health metrics.

        Options:
          --verbose    Show detailed health information
          --json       Output in JSON format

        Examples:
          mix my_system stats
          mix my_system stats --verbose --json
        """)

      {:list, _} ->
        Mix.shell().info("""
        mix my_system list <type> - List items by type

        Lists all items of the specified type with optional filtering.

        Arguments:
          type         Item type (user, post, comment)

        Options:
          --limit N    Limit results to N items
          --verbose    Show detailed item information
          --json       Output in JSON format

        Examples:
          mix my_system list user
          mix my_system list post --limit 10 --verbose
        """)

      _ ->
        show_help()
    end
  end

  defp parse_item_type(type_str) do
    case String.downcase(type_str) do
      type when type in ["user", "users"] -> {:ok, :user}
      type when type in ["post", "posts"] -> {:ok, :post}
      type when type in ["comment", "comments"] -> {:ok, :comment}
      _ -> {:error, "Invalid item type '#{type_str}'. Valid types: user, post, comment"}
    end
  end

  defp build_list_options(options) do
    []
    |> maybe_add_option(:limit, options.limit)
    |> maybe_add_option(:verbose, options.verbose)
  end

  defp build_search_options(options) do
    []
    |> maybe_add_option(:limit, options.limit || 20)
    |> maybe_add_option(:verbose, options.verbose)
  end

  defp maybe_add_option(opts, _key, nil), do: opts
  defp maybe_add_option(opts, key, value), do: Keyword.put(opts, key, value)

  defp display_item_list(type, items, options) do
    Mix.shell().info("📋 #{String.capitalize(to_string(type))} Items")
    Mix.shell().info(String.duplicate("=", 50))

    if Enum.empty?(items) do
      Mix.shell().info("No #{type} items found.")
    else
      for {item, index} <- Enum.with_index(items, 1) do
        Mix.shell().info("#{index}. #{item.name} (#{item.id})")

        if options.verbose do
          Mix.shell().info("   Created: #{format_datetime(item.created_at)}")
          Mix.shell().info("   Status: #{item.status}")

          if item.description do
            Mix.shell().info("   Description: #{String.slice(item.description, 0, 100)}...")
          end

          Mix.shell().info("")
        end
      end

      Mix.shell().info("Total: #{length(items)} #{type}#{if length(items) != 1, do: "s", else: ""}")

      if options.limit && length(items) == options.limit do
        Mix.shell().info("(Limited to #{options.limit} results)")
      end
    end
  end

  defp display_item_details(item, options) do
    Mix.shell().info("📄 #{String.capitalize(to_string(item.type))}: #{item.name}")
    Mix.shell().info(String.duplicate("=", 50))
    Mix.shell().info("ID: #{item.id}")
    Mix.shell().info("Name: #{item.name}")
    Mix.shell().info("Type: #{item.type}")
    Mix.shell().info("Status: #{colorize_status(item.status)}")
    Mix.shell().info("Created: #{format_datetime(item.created_at)}")
    Mix.shell().info("Updated: #{format_datetime(item.updated_at)}")

    if item.description do
      Mix.shell().info("\nDescription:")
      Mix.shell().info(item.description)
    end

    if options.verbose do
      Mix.shell().info("\nMetadata:")
      for {key, value} <- item.metadata || %{} do
        Mix.shell().info("  #{key}: #{format_value(value)}")
      end
    end
  end

  defp suggest_similar_items(type, id) do
    case MySystem.search(id, limit: 3) do
      [] -> :ok
      suggestions ->
        Mix.shell().info("\nSimilar items:")
        for item <- suggestions do
          Mix.shell().info("  • #{item.type}: #{item.id}")
        end
    end
  end

  defp output_json(data) do
    case Jason.encode(data, pretty: true) do
      {:ok, json} -> Mix.shell().info(json)
      {:error, reason} -> Mix.shell().error("❌ JSON encoding failed: #{inspect(reason)}")
    end
  end

  defp colorize_status(:active), do: IO.ANSI.green() <> "Active" <> IO.ANSI.reset()
  defp colorize_status(:inactive), do: IO.ANSI.yellow() <> "Inactive" <> IO.ANSI.reset()
  defp colorize_status(:error), do: IO.ANSI.red() <> "Error" <> IO.ANSI.reset()
  defp colorize_status(status), do: to_string(status)

  defp format_datetime(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> DateTime.to_string()
  end
  defp format_datetime(_), do: "Unknown"

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_value(value) when is_list(value), do: "[#{Enum.join(value, ", ")}]"
  defp format_value(value) when is_map(value), do: inspect(value, pretty: true)
  defp format_value(value), do: to_string(value)
end
```

## Key Design Principles

### Command Structure

```
mix task_name <command> [arguments] [options]

Examples:
mix my_system stats --verbose --json
mix my_system list users --limit 10
mix my_system get user "john-doe" --verbose
```

### Option Parsing Pattern

```elixir
# Use OptionParser for consistent behavior
{parsed, remaining, _invalid} = OptionParser.parse(args,
  strict: [
    limit: :integer,
    verbose: :boolean,
    json: :boolean
  ],
  aliases: [
    l: :limit,
    v: :verbose,
    j: :json
  ]
)
```

### Output Formatting

```elixir
# Human-readable output with emojis and colors
Mix.shell().info("📊 Statistics")
Mix.shell().info("=" <> String.duplicate("=", 50))
Mix.shell().info("Status: #{IO.ANSI.green()}Active#{IO.ANSI.reset()}")

# Machine-readable JSON output
if options.json do
  data |> Jason.encode!(pretty: true) |> Mix.shell().info()
end
```

## Advanced Features

### Progressive Help System

```elixir
# Command-specific help
def run(["help", command | _]) do
  show_command_help(command)
end

# Context-sensitive suggestions
def suggest_commands(invalid_command) do
  available = ["stats", "list", "search", "get", "reload"]
  suggestions = Enum.filter(available, &String.jaro_distance(&1, invalid_command) > 0.6)

  unless Enum.empty?(suggestions) do
    Mix.shell().info("Did you mean: #{Enum.join(suggestions, ", ")}?")
  end
end
```

### Tab Completion Support

```elixir
# Generate bash completion script
def generate_completion_script do
  """
  _my_system() {
    local cur prev opts commands
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    commands="stats list search get reload help"
    opts="--limit --verbose --json --help"

    case "${prev}" in
      list|get)
        COMPREPLY=( $(compgen -W "user post comment" -- ${cur}) )
        return 0
        ;;
      *)
        if [[ ${cur} == -* ]]; then
          COMPREPLY=( $(compgen -W "${opts}" -- ${cur}) )
        else
          COMPREPLY=( $(compgen -W "${commands}" -- ${cur}) )
        fi
        ;;
    esac
  }

  complete -F _my_system mix my_system
  """
end
```

### Error Handling Patterns

```elixir
# Structured error responses
defp handle_error({:error, :not_found}, context) do
  Mix.shell().error("❌ #{context.item_type} '#{context.item_id}' not found")
  suggest_alternatives(context)
end

defp handle_error({:error, :timeout}, _context) do
  Mix.shell().error("❌ Operation timed out. Try again or use --verbose for details.")
end

defp handle_error({:error, reason}, context) do
  Mix.shell().error("❌ #{context.operation} failed: #{format_error(reason)}")

  if context.verbose do
    Mix.shell().error("Details: #{inspect(reason, pretty: true)}")
  end
end
```

### Validation and Sanitization

```elixir
defp validate_arguments(command, args, options) do
  case command do
    {:get, type, id} ->
      with {:ok, validated_type} <- validate_type(type),
           {:ok, sanitized_id} <- validate_id(id) do
        {:ok, {:get, validated_type, sanitized_id}}
      end

    {:search, query} ->
      if String.length(query) >= 2 do
        {:ok, {:search, String.trim(query)}}
      else
        {:error, "Search query must be at least 2 characters"}
      end

    _ ->
      {:ok, command}
  end
end
```

## Testing Strategies

### Unit Testing

```elixir
defmodule Mix.Tasks.MySystemTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO
  import Mix.Tasks.MySystem, only: [run: 1]

  test "shows help when no arguments provided" do
    output = capture_io(fn -> run([]) end)
    assert output =~ "Usage:"
    assert output =~ "Commands:"
  end

  test "stats command with JSON output" do
    output = capture_io(fn -> run(["stats", "--json"]) end)
    assert {:ok, data} = Jason.decode(output)
    assert Map.has_key?(data, "status")
  end

  test "handles invalid commands gracefully" do
    output = capture_io(fn -> run(["invalid-command"]) end)
    assert output =~ "Unknown command: invalid-command"
  end
end
```

### Integration Testing

```elixir
test "end-to-end workflow" do
  # Create test data
  {:ok, user} = MySystem.create_user(%{name: "Test User"})

  # Test list command
  output = capture_io(fn -> run(["list", "user"]) end)
  assert output =~ "Test User"

  # Test get command
  output = capture_io(fn -> run(["get", "user", user.id]) end)
  assert output =~ "Test User"

  # Test search command
  output = capture_io(fn -> run(["search", "Test"]) end)
  assert output =~ "Test User"
end
```

## Performance Considerations

### Lazy Loading

```elixir
# Only start application when needed
def run(["help" | _]) do
  show_help()  # Don't start app for help
end

def run(args) do
  Mix.Task.run("app.start")  # Start for data operations
  execute_commands(args)
end
```

### Streaming Large Results

```elixir
defp list_items_streaming(type, options) do
  MySystem.stream_items(type)
  |> Stream.take(options.limit || 1000)
  |> Stream.with_index(1)
  |> Enum.each(fn {item, index} ->
    Mix.shell().info("#{index}. #{item.name}")
  end)
end
```

### Memory Efficiency

```elixir
# Process results in chunks
defp process_large_dataset(items, chunk_size \\ 100) do
  items
  |> Stream.chunk_every(chunk_size)
  |> Enum.each(&process_chunk/1)
end
```

## Real-World Example

The ResourceRegistry Mix task demonstrates this pattern:

```elixir
defmodule Mix.Tasks.ResourceRegistry do
  use Mix.Task

  def run(args) do
    Mix.Task.run("app.start")

    case args do
      [] -> show_help()
      ["stats" | opts] -> show_stats(opts)
      ["scan" | opts] -> trigger_scan(opts)
      ["list", type | opts] -> list_resources(type, opts)
      ["search", query | opts] -> search_resources(query, opts)
      ["get", type, id | opts] -> get_resource(type, id, opts)
      ["health" | opts] -> check_health(opts)
      _ -> show_help()
    end
  end

  # Rich formatted output with colors and emojis
  defp show_stats(opts) do
    Mix.shell().info("📊 ResourceRegistry Statistics")
    Mix.shell().info("=" <> String.duplicate("=", 50))
    # ... formatted output
  end

  # JSON support for automation
  if json do
    Mix.shell().info(Jason.encode!(stats, pretty: true))
  end
end
```

## When to Use

### ✅ Good Fit
- Complex systems with multiple operations
- Developer tools and utilities
- Administrative interfaces
- Automation and CI/CD integration
- Systems requiring both human and machine interfaces

### ❌ Poor Fit
- Simple single-purpose tasks
- Performance-critical operations
- Interactive applications
- GUI-based tools
- Real-time systems

## Related Patterns

- **Command Pattern** - For encapsulating operations
- **Strategy Pattern** - For different output formats
- **Template Method** - For consistent command structure
- **Chain of Responsibility** - For command parsing

---

**Implementation Reference**: `apps/prismatic_claude/lib/mix/tasks/resource_registry.ex`
**Related Documentation**: [ResourceRegistry Architecture](../architecture/resource-registry.md)