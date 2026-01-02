defmodule Mix.Tasks.Mcp.Config do
  @moduledoc """
  Manage MCP server configuration

  ## Usage

      mix mcp.config                       # Show current config
      mix mcp.config --validate            # Validate configuration
      mix mcp.config --enable slack        # Enable a server
      mix mcp.config --disable linear      # Disable a server
      mix mcp.config --set-priority github 3  # Set server priority

  ## Examples

      $ mix mcp.config --validate
      Validating MCP configuration...
      ✓ Configuration is valid
      ✓ All required environment variables present
      ⚠ Optional variable CONTEXT7_API_KEY not set

      $ mix mcp.config --enable slack
      ✓ Enabled server: slack
  """

  use Mix.Task

  @shortdoc "Manage MCP configuration"

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Mcp.Config.run(arg_1)
    result

    iex> Mix.Tasks.Mcp.Config.run(arg_2)
    result

    iex> Mix.Tasks.Mcp.Config.run(arg_3)
    result
  """
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} = OptionParser.parse(args,
      switches: [
        validate: :boolean,
        enable: :string,
        disable: :string,
        set_priority: :string
      ]
    )

    cond do
      Keyword.get(opts, :validate) ->
        validate_config()

      Keyword.get(opts, :enable) ->
        enable_server(Keyword.get(opts, :enable))

      Keyword.get(opts, :disable) ->
        disable_server(Keyword.get(opts, :disable))

      Keyword.get(opts, :set_priority) && positional != [] ->
        set_priority(Keyword.get(opts, :set_priority), List.first(positional))

      true ->
        show_config()
    end
  end

  defp show_config do
    IO.puts("\n" <> IO.ANSI.blue() <> "MCP Configuration" <> IO.ANSI.reset() <> "\n")

    case PrismaticClaude.McpAutoLoader.get_config() do
      {:ok, config} ->
        # Show policy
        policy = Map.get(config, "policy", %{})
        show_config_details(config, policy)

      {:error, reason} ->
        IO.puts(IO.ANSI.red() <> "Error loading config: #{inspect(reason)}" <> IO.ANSI.reset())
    end
  end

  defp show_config_details(config, policy) do
    # Show policy
    IO.puts(IO.ANSI.yellow() <> "Policy:" <> IO.ANSI.reset())
    IO.puts("  Auto-load on startup: #{Map.get(policy, "autoLoadOnStartup", false)}")
    IO.puts("  Load order: #{Map.get(policy, "loadOrder", "priority")}")
    IO.puts("  Failure mode: #{Map.get(policy, "failureMode", "continue")}")

    # Show servers
    servers = Map.get(config, "mcpServers", %{})
    IO.puts("\n" <> IO.ANSI.yellow() <> "Servers (#{map_size(servers)}):" <> IO.ANSI.reset())

    servers
    |> Enum.sort_by(fn {_name, cfg} -> Map.get(cfg, "priority", 999) end)
    |> Enum.each(fn {name, server_config} ->
      enabled = if Map.get(server_config, "enabled"), do: "✓", else: "✗"
      auto_load = if Map.get(server_config, "autoLoad"), do: "[auto]", else: ""
      priority = Map.get(server_config, "priority", "?")

      IO.puts("  #{enabled} #{String.pad_trailing(name, 20)} Priority: #{priority} #{auto_load}")
    end)

    IO.puts("")
  end

  defp validate_config do
    IO.puts("\n" <> IO.ANSI.blue() <> "Validating MCP Configuration..." <> IO.ANSI.reset() <> "\n")

    case PrismaticClaude.McpAutoLoader.get_config() do
      {:ok, config} ->
        # Validate JSON structure
        case validate_structure(config) do
          :ok ->
            IO.puts(IO.ANSI.green() <> "✓ Configuration structure is valid" <> IO.ANSI.reset())

          {:error, reason} ->
            IO.puts(IO.ANSI.red() <> "✗ Invalid structure: #{reason}" <> IO.ANSI.reset())
            exit({:shutdown, 1})
        end

        # Validate environment variables
        validate_env_vars(config)

        # Validate server configurations
        validate_servers(config)

        IO.puts("\n" <> IO.ANSI.green() <> "✓ Configuration validation complete" <> IO.ANSI.reset() <> "\n")

      {:error, reason} ->
        IO.puts(IO.ANSI.red() <> "✗ Failed to load config: #{inspect(reason)}" <> IO.ANSI.reset())
        exit({:shutdown, 1})
    end
  end

  defp validate_structure(config) do
    required_keys = ["mcpServers", "policy"]

    missing = Enum.filter(required_keys, fn key -> !Map.has_key?(config, key) end)

    case missing do
      [] -> :ok
      keys -> {:error, "Missing required keys: #{Enum.join(keys, ", ")}"}
    end
  end

  defp validate_env_vars(config) do
    IO.puts(IO.ANSI.yellow() <> "Environment Variables:" <> IO.ANSI.reset())

    servers = Map.get(config, "mcpServers", %{})

    Enum.each(servers, fn {name, server_config} ->
      env_vars = Map.get(server_config, "env", %{})

      Enum.each(env_vars, fn {_key, value} ->
        case Regex.run(~r/\$\{([^}]+)\}/, value) do
          [_, var_name] ->
            if System.get_env(var_name) do
              IO.puts("  ✓ #{var_name} (#{name})")
            else
              enabled = Map.get(server_config, "enabled", false)
              if enabled do
                IO.puts(IO.ANSI.yellow() <> "  ⚠ #{var_name} not set (required by #{name})" <> IO.ANSI.reset())
              else
                IO.puts(IO.ANSI.light_black() <> "  ○ #{var_name} not set (#{name} disabled)" <> IO.ANSI.reset())
              end
            end

          nil ->
            :ok
        end
      end)
    end)
  end

  defp validate_servers(config) do
    IO.puts("\n" <> IO.ANSI.yellow() <> "Server Configurations:" <> IO.ANSI.reset())

    servers = Map.get(config, "mcpServers", %{})

    Enum.each(servers, fn {name, server_config} ->
      errors = []

      # Check required fields
      errors = if !Map.has_key?(server_config, "type") do
        ["missing 'type'" | errors]
      else
        errors
      end

      errors = if !Map.has_key?(server_config, "enabled") do
        ["missing 'enabled'" | errors]
      else
        errors
      end

      # Type-specific validation
      type = Map.get(server_config, "type")
      errors = case type do
        "http" ->
          if !Map.has_key?(server_config, "baseUrl") do
            ["missing 'baseUrl' for HTTP server" | errors]
          else
            errors
          end

        "stdio" ->
          if !Map.has_key?(server_config, "command") do
            ["missing 'command' for stdio server" | errors]
          else
            errors
          end

        _ ->
          errors
      end

      case errors do
        [] ->
          IO.puts("  ✓ #{name}")

        issues ->
          IO.puts(IO.ANSI.red() <> "  ✗ #{name}: #{Enum.join(issues, ", ")}" <> IO.ANSI.reset())
      end
    end)
  end

  defp enable_server(server_name) do
    case PrismaticClaude.McpAutoLoader.toggle_server(server_name, true) do
      {:ok, :enabled} ->
        IO.puts(IO.ANSI.green() <> "✓ Enabled server: #{server_name}" <> IO.ANSI.reset())

      {:error, :server_not_found} ->
        Mix.shell().error("Server not found: #{server_name}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Failed to enable server: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp disable_server(server_name) do
    case PrismaticClaude.McpAutoLoader.toggle_server(server_name, false) do
      {:ok, :disabled} ->
        IO.puts(IO.ANSI.green() <> "✓ Disabled server: #{server_name}" <> IO.ANSI.reset())

      {:error, :server_not_found} ->
        Mix.shell().error("Server not found: #{server_name}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Failed to disable server: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp set_priority(server_name, priority_str) do
    case Integer.parse(priority_str) do
      {priority, ""} ->
        # Update configuration
        config = PrismaticClaude.McpAutoLoader.get_config()

        case get_in(config, ["mcpServers", server_name]) do
          nil ->
            Mix.shell().error("Server not found: #{server_name}")
            exit({:shutdown, 1})

          _server_config ->
            new_config = put_in(config, ["mcpServers", server_name, "priority"], priority)

            # Save configuration
            config_file = Path.join(File.cwd!(), ".claude/mcp-servers.json")

            case Jason.encode(new_config, pretty: true) do
              {:ok, json} ->
                File.write!(config_file, json)
                IO.puts(IO.ANSI.green() <> "✓ Set priority for #{server_name} to #{priority}" <> IO.ANSI.reset())

              {:error, reason} ->
                Mix.shell().error("Failed to save configuration: #{inspect(reason)}")
                exit({:shutdown, 1})
            end
        end

      _ ->
        Mix.shell().error("Invalid priority: #{priority_str}")
        exit({:shutdown, 1})
    end
  end
end
