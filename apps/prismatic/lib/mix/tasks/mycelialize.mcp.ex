defmodule Mix.Tasks.Mycelialize.Mcp do
  @moduledoc """
  MCP integration commands for Mycelialize.

  Provides direct MCP server interaction, health monitoring, and diagnostic tools.

  ## Actions

    * `health` - Check MCP server health
    * `status` - Show comprehensive mycelium+MCP status
    * `diagnose` - Run diagnostic checks
    * `broadcast` - Broadcast a message to MCP topic
    * `blackboard` - Interact with MCP blackboard
    * `test` - Run MCP connectivity tests

  ## Usage

      # Health check
      mix mycelialize.mcp health

      # Full status
      mix mycelialize.mcp status

      # Diagnostic
      mix mycelialize.mcp diagnose

      # Broadcast message
      mix mycelialize.mcp broadcast --topic mycelium:test --message "hello"

      # Blackboard operations
      mix mycelialize.mcp blackboard get mycelium:network:health
      mix mycelialize.mcp blackboard set mycelium:test '{"foo":"bar"}'

      # Connectivity test
      mix mycelialize.mcp test

  ## Options

    * `--verbose` - Show detailed output
    * `--json` - Output in JSON format

  AUTHORITY: Mycelium MCP Integration
  DOCTRINE: NO MERCY, NO DOUBTS
  """

  use Mix.Task

  require Logger

  alias Prismatic.CLI.UI
  alias Prismatic.Mycelium.Helpers
  alias Prismatic.Mycelium.MCPClient

  @shortdoc "MCP integration commands for Mycelialize"

  @valid_actions ~w(health status diagnose broadcast blackboard test)

  @switches [
    verbose: :boolean,
    json: :boolean,
    topic: :string,
    message: :string
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    # Start essential dependencies
    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, _} = Application.ensure_all_started(:ssl)
    {:ok, _} = Application.ensure_all_started(:jason)

    # Start application for Commander
    Mix.Task.run("app.start", ["--no-start"])

    # Try to start prismatic but don't fail if it can't
    case Application.ensure_all_started(:prismatic) do
      {:ok, _} -> :ok
      {:error, _} -> :ok
    end

    {opts, positional, _invalid} = OptionParser.parse(args, switches: @switches)

    action = List.first(positional) || "status"
    action_args = Enum.drop(positional, 1)

    if action not in @valid_actions do
      Mix.shell().error("Invalid action: #{action}")
      Mix.shell().info("Valid actions: #{Enum.join(@valid_actions, ", ")}")
      exit({:shutdown, 1})
    end

    execute_action(action, action_args, opts)
  end

  # ============================================================================
  # Actions
  # ============================================================================

  @spec execute_action(String.t(), [String.t()], keyword()) :: :ok
  defp execute_action("health", _args, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    json = Keyword.get(opts, :json, false)

    print_header("MCP HEALTH CHECK")

    start_time = System.monotonic_time(:millisecond)

    case MCPClient.health() do
      {:ok, data} ->
        duration = System.monotonic_time(:millisecond) - start_time

        if json do
          output_json(%{status: "healthy", data: data, duration_ms: duration})
        else
          Mix.shell().info("#{IO.ANSI.green()}[OK] MCP Server Healthy#{IO.ANSI.reset()}")
          Mix.shell().info("Response time: #{duration}ms")

          if verbose do
            Mix.shell().info("")
            Mix.shell().info("Response data:")
            Mix.shell().info(inspect(data, pretty: true))
          end
        end

      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time

        if json do
          output_json(%{status: "error", error: inspect(reason), duration_ms: duration})
        else
          Mix.shell().error("#{IO.ANSI.red()}[!!] MCP Server Unhealthy#{IO.ANSI.reset()}")
          Mix.shell().error("Error: #{inspect(reason)}")
          Mix.shell().info("Response time: #{duration}ms")
        end
    end

    :ok
  end

  defp execute_action("status", _args, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    json = Keyword.get(opts, :json, false)

    print_header("MYCELIUM + MCP STATUS")

    case Helpers.status() do
      {:ok, status} ->
        if json do
          output_json(status)
        else
          print_status(status, verbose)
        end

      {:error, reason} ->
        if json do
          output_json(%{status: "error", error: inspect(reason)})
        else
          Mix.shell().error("Status check failed: #{inspect(reason)}")
        end
    end

    :ok
  end

  defp execute_action("diagnose", _args, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    json = Keyword.get(opts, :json, false)

    print_header("MYCELIUM DIAGNOSTIC")

    results = run_diagnostic(verbose)

    if json do
      output_json(results)
    else
      print_diagnostic_results(results)
    end

    :ok
  end

  defp execute_action("broadcast", _args, opts) do
    topic = Keyword.get(opts, :topic, "mycelium:test")
    message_str = Keyword.get(opts, :message, "{}")

    message =
      case Jason.decode(message_str) do
        {:ok, decoded} -> decoded
        {:error, _} -> %{message: message_str}
      end

    print_header("MCP BROADCAST")

    Mix.shell().info("Topic: #{topic}")
    Mix.shell().info("Message: #{inspect(message)}")
    Mix.shell().info("")

    case MCPClient.broadcast(topic, message) do
      :ok ->
        Mix.shell().info("#{IO.ANSI.green()}[OK] Broadcast successful#{IO.ANSI.reset()}")

      {:error, reason} ->
        Mix.shell().error(
          "#{IO.ANSI.red()}[!!] Broadcast failed: #{inspect(reason)}#{IO.ANSI.reset()}"
        )
    end

    :ok
  end

  defp execute_action("blackboard", args, opts) do
    json = Keyword.get(opts, :json, false)

    case args do
      ["get", key] ->
        execute_blackboard_get(key, json)

      ["set", key, value] ->
        execute_blackboard_set(key, value, json)

      ["append", key, value] ->
        execute_blackboard_append(key, value, json)

      _ ->
        Mix.shell().error("Usage: mix mycelialize.mcp blackboard [get|set|append] KEY [VALUE]")
        exit({:shutdown, 1})
    end

    :ok
  end

  defp execute_action("test", _args, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    json = Keyword.get(opts, :json, false)

    print_header("MCP CONNECTIVITY TEST")

    results = run_connectivity_test(verbose)

    if json do
      output_json(results)
    else
      print_test_results(results)
    end

    :ok
  end

  # ============================================================================
  # Blackboard Operations
  # ============================================================================

  defp execute_blackboard_get(key, json) do
    print_header("BLACKBOARD GET")

    case MCPClient.blackboard_get(key) do
      {:ok, value} ->
        if json do
          output_json(%{key: key, value: value})
        else
          Mix.shell().info("Key: #{key}")
          Mix.shell().info("Value: #{inspect(value, pretty: true)}")
        end

      {:error, reason} ->
        if json do
          output_json(%{key: key, error: inspect(reason)})
        else
          Mix.shell().error("Get failed: #{inspect(reason)}")
        end
    end
  end

  defp execute_blackboard_set(key, value_str, json) do
    print_header("BLACKBOARD SET")

    value =
      case Jason.decode(value_str) do
        {:ok, decoded} -> decoded
        {:error, _} -> %{value: value_str}
      end

    case MCPClient.blackboard_set(key, value) do
      :ok ->
        if json do
          output_json(%{key: key, status: "set"})
        else
          Mix.shell().info("#{IO.ANSI.green()}[OK] Set #{key}#{IO.ANSI.reset()}")
        end

      {:error, reason} ->
        if json do
          output_json(%{key: key, error: inspect(reason)})
        else
          Mix.shell().error("Set failed: #{inspect(reason)}")
        end
    end
  end

  defp execute_blackboard_append(key, value_str, json) do
    print_header("BLACKBOARD APPEND")

    value =
      case Jason.decode(value_str) do
        {:ok, decoded} -> decoded
        {:error, _} -> %{value: value_str}
      end

    case MCPClient.blackboard_append(key, value) do
      :ok ->
        if json do
          output_json(%{key: key, status: "appended"})
        else
          Mix.shell().info("#{IO.ANSI.green()}[OK] Appended to #{key}#{IO.ANSI.reset()}")
        end

      {:error, reason} ->
        if json do
          output_json(%{key: key, error: inspect(reason)})
        else
          Mix.shell().error("Append failed: #{inspect(reason)}")
        end
    end
  end

  # ============================================================================
  # Diagnostic & Tests
  # ============================================================================

  defp run_diagnostic(verbose) do
    checks = [
      {:mcp_health, fn -> check_mcp_health() end},
      {:mcp_exec, fn -> check_mcp_exec() end},
      {:commander_status, fn -> check_commander() end},
      {:network_health, fn -> check_network_health() end}
    ]

    results =
      Enum.map(checks, fn {name, check_fn} ->
        start = System.monotonic_time(:microsecond)
        result = check_fn.()
        duration = System.monotonic_time(:microsecond) - start

        if verbose do
          Logger.info("[Diagnostic] #{name}: #{inspect(result)} (#{duration}us)")
        end

        {name, result, duration}
      end)

    passed = Enum.count(results, fn {_, result, _} -> result == :ok end)
    total = length(results)

    %{
      checks: results,
      passed: passed,
      total: total,
      all_passed: passed == total
    }
  end

  defp check_mcp_health do
    case MCPClient.health() do
      {:ok, %{"status" => "healthy"}} -> :ok
      {:ok, _} -> {:error, :unhealthy}
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_mcp_exec do
    # Try a simple blackboard operation
    case MCPClient.exec("blackboard.get", %{key: "mycelium:diagnostic:test"},
           skip_health_check: true
         ) do
      {:ok, _} -> :ok
      # Key not found is OK
      {:error, {:http_error, 404}} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_commander do
    case Prismatic.Mycelium.Commander.status() do
      {:ok, %{status: :active}} -> :ok
      {:ok, %{status: status}} -> {:error, {:inactive, status}}
      {:error, reason} -> {:error, reason}
    end
  rescue
    _ -> {:error, :not_running}
  end

  defp check_network_health do
    case Prismatic.Mycelium.Commander.get_network_health() do
      {:ok, %{overall_health: health}} when health >= 0.5 -> :ok
      {:ok, %{overall_health: health}} -> {:error, {:low_health, health}}
      {:error, reason} -> {:error, reason}
    end
  rescue
    _ -> {:error, :not_available}
  end

  defp run_connectivity_test(verbose) do
    tests = [
      {:http_connection, fn -> test_http_connection() end},
      {:health_endpoint, fn -> test_health_endpoint() end},
      {:exec_endpoint, fn -> test_exec_endpoint() end},
      {:broadcast_roundtrip, fn -> test_broadcast_roundtrip() end}
    ]

    results =
      Enum.map(tests, fn {name, test_fn} ->
        start = System.monotonic_time(:millisecond)
        result = test_fn.()
        duration = System.monotonic_time(:millisecond) - start

        if verbose do
          Logger.info("[Test] #{name}: #{inspect(result)} (#{duration}ms)")
        end

        {name, result, duration}
      end)

    passed =
      Enum.count(results, fn {_, result, _} -> match?({:ok, _}, result) or result == :ok end)

    total = length(results)

    %{
      tests: results,
      passed: passed,
      total: total,
      all_passed: passed == total
    }
  end

  defp test_http_connection do
    url = MCPClient.base_url()

    case :httpc.request(:get, {to_charlist(url), []}, [{:timeout, 2000}], []) do
      {:ok, {{_, status, _}, _, _}} -> {:ok, status}
      {:error, reason} -> {:error, reason}
    end
  end

  defp test_health_endpoint do
    case MCPClient.health() do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp test_exec_endpoint do
    case MCPClient.exec("blackboard.get", %{key: "test"}, skip_health_check: true) do
      {:ok, _} -> :ok
      {:error, {:http_error, 404}} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp test_broadcast_roundtrip do
    test_id = "test_#{:rand.uniform(100_000)}"
    topic = "mycelium:connectivity:test"

    case MCPClient.broadcast(topic, %{test_id: test_id, timestamp: DateTime.utc_now()}) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # ============================================================================
  # Output Helpers
  # ============================================================================

  defp print_header(title) do
    if Code.ensure_loaded?(UI) do
      UI.header(title, :mycelium)
    else
      Mix.shell().info("")
      Mix.shell().info("==========================================================")
      Mix.shell().info("  #{title}")
      Mix.shell().info("==========================================================")
      Mix.shell().info("")
    end
  end

  defp print_status(status, verbose) do
    mcp_color = if status.mcp == :healthy, do: IO.ANSI.green(), else: IO.ANSI.red()
    cmd_color = if status.commander == :active, do: IO.ANSI.green(), else: IO.ANSI.red()

    Mix.shell().info(
      "MCP Server:    #{mcp_color}#{status.mcp |> to_string() |> String.upcase()}#{IO.ANSI.reset()}"
    )

    Mix.shell().info(
      "Commander:     #{cmd_color}#{status.commander |> to_string() |> String.upcase()}#{IO.ANSI.reset()}"
    )

    Mix.shell().info("Commander ID:  #{status.commander_id || "N/A"}")
    Mix.shell().info("Uptime:        #{status.uptime_seconds}s")
    Mix.shell().info("Generation:    #{status.evolution_generation}")
    Mix.shell().info("Timestamp:     #{status.timestamp}")

    if verbose do
      Mix.shell().info("")
      Mix.shell().info("Metrics:")

      Enum.each(status.metrics, fn {k, v} ->
        Mix.shell().info("  #{k}: #{v}")
      end)
    end

    Mix.shell().info("")

    overall =
      if status.mcp == :healthy and status.commander == :active do
        "#{IO.ANSI.green()}[OK] SYSTEM READY#{IO.ANSI.reset()}"
      else
        "#{IO.ANSI.red()}[!!] SYSTEM NOT READY#{IO.ANSI.reset()}"
      end

    Mix.shell().info(overall)
  end

  defp print_diagnostic_results(results) do
    Enum.each(results.checks, fn {name, result, duration} ->
      icon =
        if result == :ok,
          do: "#{IO.ANSI.green()}[OK]#{IO.ANSI.reset()}",
          else: "#{IO.ANSI.red()}[!!]#{IO.ANSI.reset()}"

      result_str = if result == :ok, do: "passed", else: inspect(result)
      Mix.shell().info("#{icon} #{name}: #{result_str} (#{div(duration, 1000)}ms)")
    end)

    Mix.shell().info("")

    if results.all_passed do
      Mix.shell().info("#{IO.ANSI.green()}All #{results.total} checks passed#{IO.ANSI.reset()}")
    else
      Mix.shell().error(
        "#{IO.ANSI.red()}#{results.passed}/#{results.total} checks passed#{IO.ANSI.reset()}"
      )
    end
  end

  defp print_test_results(results) do
    Enum.each(results.tests, fn {name, result, duration} ->
      {icon, result_str} =
        case result do
          :ok -> {"#{IO.ANSI.green()}[OK]#{IO.ANSI.reset()}", "passed"}
          {:ok, _} -> {"#{IO.ANSI.green()}[OK]#{IO.ANSI.reset()}", "passed"}
          {:error, reason} -> {"#{IO.ANSI.red()}[!!]#{IO.ANSI.reset()}", inspect(reason)}
        end

      Mix.shell().info("#{icon} #{name}: #{result_str} (#{duration}ms)")
    end)

    Mix.shell().info("")

    if results.all_passed do
      Mix.shell().info("#{IO.ANSI.green()}All #{results.total} tests passed#{IO.ANSI.reset()}")
    else
      Mix.shell().error(
        "#{IO.ANSI.red()}#{results.passed}/#{results.total} tests passed#{IO.ANSI.reset()}"
      )
    end
  end

  defp output_json(data) do
    json = Jason.encode!(data, pretty: true)
    Mix.shell().info(json)
  end
end
