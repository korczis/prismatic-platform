defmodule Mix.Tasks.ResourceRegistry do
  @moduledoc """
  Mix tasks for interacting with the PrismaticClaude ResourceRegistry system.

  ## Available Commands

      mix resource_registry stats          # Show registry statistics
      mix resource_registry scan           # Trigger manual scan
      mix resource_registry list <type>    # List resources by type
      mix resource_registry search <query> # Search resources
      mix resource_registry get <type> <id> # Get specific resource
      mix resource_registry health         # Check health status

  ## Examples

      mix resource_registry stats
      mix resource_registry list agent
      mix resource_registry search "orchestration"
      mix resource_registry get agent "archer-supreme"
      mix resource_registry scan --verbose

  ## Options

      --limit N       # Limit results (for list/search commands)
      --verbose       # Show verbose output
      --json          # Output in JSON format
  """

  use Mix.Task

  alias PrismaticClaude.ResourceRegistry

  @shortdoc "Interact with the ResourceRegistry system"

  @impl Mix.Task
  def run(args) do
    # Start the application to ensure ResourceRegistry is running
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

  defp show_help do
    Mix.shell().info("""
    ResourceRegistry - Dynamic .claude/.aiad resource loading system

    Usage:
        mix resource_registry <command> [options]

    Commands:
        stats                    Show registry statistics and health
        scan                     Trigger manual resource scan
        list <type>              List all resources of given type
        search <query>           Search resources by content/metadata
        get <type> <id>          Get specific resource details
        health                   Check system health

    Resource Types:
        agent, command, policy, workflow, session, metadata

    Options:
        --limit N               Limit number of results
        --verbose               Show detailed output
        --json                  Output in JSON format

    Examples:
        mix resource_registry stats
        mix resource_registry list agent --limit 10
        mix resource_registry search "orchestration" --json
        mix resource_registry get agent "archer-supreme" --verbose
        mix resource_registry scan --verbose
    """)
  end

  defp show_stats(opts) do
    verbose = "--verbose" in opts
    json = "--json" in opts

    stats = ResourceRegistry.stats()

    if json do
      Mix.shell().info(Jason.encode!(stats, pretty: true))
    else
      Mix.shell().info("📊 ResourceRegistry Statistics")
      Mix.shell().info("=" <> String.duplicate("=", 50))
      Mix.shell().info("Status: #{colorize_status(stats.status)}")
      Mix.shell().info("")
      Mix.shell().info("Resource Counts:")
      Mix.shell().info("  Agents:    #{stats.agents_count}")
      Mix.shell().info("  Commands:  #{stats.commands_count}")
      Mix.shell().info("  Policies:  #{stats.policies_count}")
      Mix.shell().info("  Workflows: #{stats.workflows_count}")
      Mix.shell().info("  Sessions:  #{stats.sessions_count}")
      Mix.shell().info("  Metadata:  #{stats.metadata_count}")
      Mix.shell().info("  ─────────────────")
      Mix.shell().info("  Total:     #{stats.total_resources}")
      Mix.shell().info("")
      Mix.shell().info("Scan Information:")
      Mix.shell().info("  Scan Count: #{stats.scan_count}")

      if stats.last_scan do
        Mix.shell().info("  Last Scan:  #{format_datetime(stats.last_scan)}")
      else
        Mix.shell().info("  Last Scan:  Never")
      end

      if verbose do
        Mix.shell().info("")
        Mix.shell().info("Health Check Details:")
        health_status = ResourceRegistry.health()
        Mix.shell().info("  ETS Tables: #{if health_status == :ok, do: "✓ All accessible", else: "✗ Issues detected"}")
      end
    end
  end

  defp trigger_scan(opts) do
    verbose = "--verbose" in opts
    json = "--json" in opts

    if verbose do
      Mix.shell().info("🔄 Triggering resource scan...")
    end

    start_time = System.monotonic_time(:millisecond)

    case ResourceRegistry.rescan_sync() do
      {:ok, result} ->
        end_time = System.monotonic_time(:millisecond)
        total_duration = end_time - start_time

        if json do
          result_with_total_duration = Map.put(result, :total_duration_ms, total_duration)
          Mix.shell().info(Jason.encode!(result_with_total_duration, pretty: true))
        else
          Mix.shell().info("✅ Scan completed successfully!")
          Mix.shell().info("  Resources loaded: #{result.loaded}")
          Mix.shell().info("  Errors: #{result.errors}")
          Mix.shell().info("  Scan duration: #{result.duration_ms}ms")
          Mix.shell().info("  Total duration: #{total_duration}ms")

          if verbose and result.errors > 0 do
            Mix.shell().info("")
            Mix.shell().info("⚠️  Some errors occurred during scanning.")
            Mix.shell().info("   Check application logs for details.")
          end
        end

      {:error, reason} ->
        Mix.shell().error("❌ Scan failed: #{inspect(reason)}")
    end
  end

  defp list_resources(type_str, opts) do
    limit = parse_limit(opts)
    verbose = "--verbose" in opts
    json = "--json" in opts

    case parse_resource_type(type_str) do
      {:ok, type} ->
        list_opts = if limit, do: [limit: limit], else: []
        resources = ResourceRegistry.list(type, list_opts)

        if json do
          Mix.shell().info(Jason.encode!(resources, pretty: true))
        else
          Mix.shell().info("📋 #{String.capitalize(to_string(type))} Resources")
          Mix.shell().info("=" <> String.duplicate("=", 50))

          if Enum.empty?(resources) do
            Mix.shell().info("No #{type} resources found.")
          else
            for {resource, index} <- Enum.with_index(resources, 1) do
              Mix.shell().info("#{index}. #{resource.name} (#{resource.id})")

              if verbose do
                Mix.shell().info("   Source: #{resource.source}")
                Mix.shell().info("   Path: #{resource.path}")
                Mix.shell().info("   Modified: #{format_datetime(resource.file_modified_at)}")

                if not Enum.empty?(resource.parsed_metadata) do
                  if domain = resource.parsed_metadata["domain"] do
                    Mix.shell().info("   Domain: #{domain}")
                  end

                  if version = resource.parsed_metadata["version"] do
                    Mix.shell().info("   Version: #{version}")
                  end
                end

                Mix.shell().info("")
              end
            end

            Mix.shell().info("Total: #{length(resources)} #{type}#{if length(resources) != 1, do: "s", else: ""}")

            if limit && length(resources) == limit do
              Mix.shell().info("(Limited to #{limit} results)")
            end
          end
        end

      {:error, reason} ->
        Mix.shell().error("❌ #{reason}")
    end
  end

  defp search_resources(query, opts) when is_binary(query) do
    limit = parse_limit(opts) || 20
    verbose = "--verbose" in opts
    json = "--json" in opts

    search_opts = [limit: limit]
    results = ResourceRegistry.search(query, search_opts)

    if json do
      Mix.shell().info(Jason.encode!(results, pretty: true))
    else
      Mix.shell().info("🔍 Search Results for \"#{query}\"")
      Mix.shell().info("=" <> String.duplicate("=", 50))

      if Enum.empty?(results) do
        Mix.shell().info("No resources found matching \"#{query}\".")
      else
        # Group by type for better presentation
        grouped = Enum.group_by(results, & &1.type)

        for {type, resources} <- grouped do
          Mix.shell().info("\n#{String.capitalize(to_string(type))}s (#{length(resources)}):")

          for resource <- resources do
            Mix.shell().info("  • #{resource.name} (#{resource.id})")

            if verbose do
              Mix.shell().info("    Source: #{resource.source}")
              Mix.shell().info("    Path: #{resource.path}")

              if domain = resource.parsed_metadata["domain"] do
                Mix.shell().info("    Domain: #{domain}")
              end
            end
          end
        end

        Mix.shell().info("")
        Mix.shell().info("Total: #{length(results)} result#{if length(results) != 1, do: "s", else: ""}")

        if length(results) == limit do
          Mix.shell().info("(Limited to #{limit} results - use --limit to change)")
        end
      end
    end
  end

  defp get_resource(type_str, id, opts) do
    verbose = "--verbose" in opts
    json = "--json" in opts

    case parse_resource_type(type_str) do
      {:ok, type} ->
        case ResourceRegistry.lookup(type, id) do
          {:ok, resource} ->
            if json do
              Mix.shell().info(Jason.encode!(resource, pretty: true))
            else
              Mix.shell().info("📄 #{String.capitalize(to_string(type))}: #{resource.name}")
              Mix.shell().info("=" <> String.duplicate("=", 50))
              Mix.shell().info("ID: #{resource.id}")
              Mix.shell().info("Name: #{resource.name}")
              Mix.shell().info("Type: #{resource.type}")
              Mix.shell().info("Source: #{resource.source}")
              Mix.shell().info("Path: #{resource.path}")
              Mix.shell().info("Hash: #{String.slice(resource.hash, 0, 12)}...")
              Mix.shell().info("Loaded: #{format_datetime(resource.loaded_at)}")
              Mix.shell().info("Modified: #{format_datetime(resource.file_modified_at)}")

              Mix.shell().info("\nFile Metadata:")
              Mix.shell().info("  Size: #{resource.metadata.file_size} bytes")
              Mix.shell().info("  Lines: #{resource.metadata.line_count}")
              Mix.shell().info("  Extension: #{resource.metadata.extension}")

              unless Enum.empty?(resource.parsed_metadata) do
                Mix.shell().info("\nParsed Metadata:")

                for {key, value} <- resource.parsed_metadata do
                  formatted_value = case value do
                    list when is_list(list) -> "[#{Enum.join(list, ", ")}]"
                    map when is_map(map) -> Jason.encode!(map)
                    other -> to_string(other)
                  end

                  Mix.shell().info("  #{key}: #{formatted_value}")
                end
              end

              if verbose do
                Mix.shell().info("\nContent Preview:")
                content_preview = resource.content
                |> String.split("\n")
                |> Enum.take(10)
                |> Enum.join("\n")

                Mix.shell().info(content_preview)

                if String.contains?(resource.content, "\n") and
                   length(String.split(resource.content, "\n")) > 10 do
                  Mix.shell().info("\n... (content truncated)")
                end
              end
            end

          {:error, :not_found} ->
            Mix.shell().error("❌ #{String.capitalize(to_string(type))} '#{id}' not found.")

            # Suggest similar resources
            suggestions = ResourceRegistry.search(id, limit: 5)

            unless Enum.empty?(suggestions) do
              Mix.shell().info("\nSimilar resources:")

              for resource <- suggestions do
                Mix.shell().info("  • #{resource.type}: #{resource.id}")
              end
            end
        end

      {:error, reason} ->
        Mix.shell().error("❌ #{reason}")
    end
  end

  defp check_health(opts) do
    json = "--json" in opts

    health_status = ResourceRegistry.health()
    stats = ResourceRegistry.stats()

    if json do
      health_data = %{
        status: health_status,
        registry_status: stats.status,
        tables_accessible: health_status == :ok,
        total_resources: stats.total_resources,
        last_scan: stats.last_scan
      }

      Mix.shell().info(Jason.encode!(health_data, pretty: true))
    else
      Mix.shell().info("🏥 ResourceRegistry Health Check")
      Mix.shell().info("=" <> String.duplicate("=", 50))

      overall_status = if health_status == :ok and stats.status == :healthy do
        :healthy
      else
        :unhealthy
      end

      Mix.shell().info("Overall Status: #{colorize_status(overall_status)}")
      Mix.shell().info("ETS Tables: #{if health_status == :ok, do: "✓ All accessible", else: "✗ Issues detected"}")
      Mix.shell().info("Registry Status: #{colorize_status(stats.status)}")
      Mix.shell().info("Total Resources: #{stats.total_resources}")

      if stats.last_scan do
        Mix.shell().info("Last Scan: #{format_datetime(stats.last_scan)}")
      else
        Mix.shell().info("Last Scan: Never")
      end

      if overall_status == :healthy do
        Mix.shell().info("\n✅ All systems operational")
      else
        Mix.shell().info("\n⚠️  Issues detected - check application logs")
      end
    end
  end

  # Helper functions

  defp parse_resource_type(type_str) do
    case String.downcase(type_str) do
      type when type in ["agent", "agents"] -> {:ok, :agent}
      type when type in ["command", "commands", "cmd"] -> {:ok, :command}
      type when type in ["policy", "policies"] -> {:ok, :policy}
      type when type in ["workflow", "workflows"] -> {:ok, :workflow}
      type when type in ["session", "sessions"] -> {:ok, :session}
      type when type in ["metadata", "meta"] -> {:ok, :metadata}
      _ -> {:error, "Invalid resource type '#{type_str}'. Valid types: agent, command, policy, workflow, session, metadata"}
    end
  end

  defp parse_limit(opts) do
    case Enum.find(opts, &String.starts_with?(&1, "--limit")) do
      "--limit=" <> limit_str ->
        case Integer.parse(limit_str) do
          {limit, ""} when limit > 0 -> limit
          _ -> nil
        end

      "--limit" ->
        # Look for next argument
        case Enum.find_index(opts, &(&1 == "--limit")) do
          nil -> nil
          index ->
            case Enum.at(opts, index + 1) do
              nil -> nil
              limit_str ->
                case Integer.parse(limit_str) do
                  {limit, ""} when limit > 0 -> limit
                  _ -> nil
                end
            end
        end

      _ ->
        nil
    end
  end

  defp colorize_status(:healthy), do: IO.ANSI.green() <> "Healthy" <> IO.ANSI.reset()
  defp colorize_status(:ok), do: IO.ANSI.green() <> "OK" <> IO.ANSI.reset()
  defp colorize_status(:unhealthy), do: IO.ANSI.red() <> "Unhealthy" <> IO.ANSI.reset()
  defp colorize_status(:error), do: IO.ANSI.red() <> "Error" <> IO.ANSI.reset()
  defp colorize_status(status), do: to_string(status)

  defp format_datetime(%DateTime{} = dt) do
    dt
    |> DateTime.truncate(:second)
    |> DateTime.to_string()
  end

  defp format_datetime(_), do: "Unknown"
end
