#!/usr/bin/env elixir

defmodule WebSocketStabilityTest do
  @moduledoc """
  WebSocket Connection Stability Test for Zero-Downtime Deployment

  Tests WebSocket connections during deployment to ensure:
  1. Existing connections are maintained
  2. New connections can be established
  3. Messages flow correctly during deployment
  4. Reconnection logic works properly

  Usage:
    ./scripts/websocket-stability-test.exs --url wss://app.example.com/live/websocket
    ./scripts/websocket-stability-test.exs --duration 300 --connections 10
  """

  require Logger

  @default_duration 300  # 5 minutes
  @default_connections 5
  @default_message_interval 5000  # 5 seconds
  @reconnect_delay 1000  # 1 second

  def main(args \\ []) do
    opts = parse_args(args)

    IO.puts("🔌 WebSocket Stability Test Starting")
    IO.puts("=" |> String.duplicate(50))
    IO.puts("URL:           #{opts.url}")
    IO.puts("Duration:      #{opts.duration}s")
    IO.puts("Connections:   #{opts.connections}")
    IO.puts("Message Rate:  #{div(@default_message_interval, 1000)}s")
    IO.puts("")

    # Initialize statistics
    stats = %{
      connections_started: 0,
      connections_active: 0,
      connections_failed: 0,
      messages_sent: 0,
      messages_received: 0,
      reconnections: 0,
      start_time: System.monotonic_time(:second)
    }

    # Start supervision tree
    {:ok, supervisor} = Task.Supervisor.start_link()

    # Start WebSocket connections
    connection_tasks = start_websocket_connections(supervisor, opts, stats)

    # Monitor connections
    monitor_connections(connection_tasks, opts, stats)

    # Generate final report
    generate_stability_report(stats, opts)

    # Clean up
    Task.Supervisor.stop(supervisor)

    # Exit with appropriate code
    exit_code = if stats.connections_failed > stats.connections_started * 0.1 do
      IO.puts("❌ STABILITY TEST FAILED - High failure rate")
      1
    else
      IO.puts("✅ STABILITY TEST PASSED")
      0
    end

    System.halt(exit_code)
  end

  defp parse_args(args) do
    defaults = %{
      url: "wss://#{System.get_env("FLY_APP_NAME", "prismatic-prod")}.fly.dev/live/websocket",
      duration: @default_duration,
      connections: @default_connections,
      verbose: false
    }

    Enum.reduce(args, defaults, fn
      "--url", acc -> Map.put(acc, :_next_url, true)
      url, %{_next_url: true} = acc -> acc |> Map.delete(:_next_url) |> Map.put(:url, url)

      "--duration", acc -> Map.put(acc, :_next_duration, true)
      duration, %{_next_duration: true} = acc ->
        acc |> Map.delete(:_next_duration) |> Map.put(:duration, String.to_integer(duration))

      "--connections", acc -> Map.put(acc, :_next_connections, true)
      conn_count, %{_next_connections: true} = acc ->
        acc |> Map.delete(:_next_connections) |> Map.put(:connections, String.to_integer(conn_count))

      "--verbose", acc -> Map.put(acc, :verbose, true)

      "--help", _acc ->
        print_help()
        System.halt(0)

      unknown, acc ->
        IO.puts("Warning: Unknown argument #{unknown}")
        acc
    end)
  end

  defp print_help do
    IO.puts """
    WebSocket Stability Test for Zero-Downtime Deployment

    Usage:
      ./scripts/websocket-stability-test.exs [OPTIONS]

    Options:
      --url URL              WebSocket URL to test
      --duration SECONDS     Test duration in seconds
      --connections COUNT    Number of concurrent connections
      --verbose              Enable verbose logging
      --help                 Show this help

    Examples:
      ./scripts/websocket-stability-test.exs
      ./scripts/websocket-stability-test.exs --duration 600 --connections 10
      ./scripts/websocket-stability-test.exs --url wss://staging.example.com/ws
    """
  end

  defp start_websocket_connections(supervisor, opts, stats) do
    IO.puts("🚀 Starting #{opts.connections} WebSocket connections...")

    Enum.map(1..opts.connections, fn conn_id ->
      Task.Supervisor.async(supervisor, fn ->
        websocket_connection_worker(conn_id, opts, stats)
      end)
    end)
  end

  defp websocket_connection_worker(conn_id, opts, initial_stats) do
    stats = Agent.start_link(fn -> initial_stats end)

    connection_loop(conn_id, opts, stats, 0)
  end

  defp connection_loop(conn_id, opts, stats_agent, attempt) do
    start_time = System.monotonic_time(:second)
    end_time = start_time + opts.duration

    try do
      # Attempt WebSocket connection
      connection_result = establish_websocket_connection(conn_id, opts, stats_agent)

      case connection_result do
        {:ok, socket} ->
          Agent.update(stats_agent, fn stats ->
            %{stats | connections_started: stats.connections_started + 1,
                      connections_active: stats.connections_active + 1}
          end)

          if opts.verbose do
            IO.puts("[#{conn_id}] Connection established (attempt #{attempt + 1})")
          end

          # Run connection until duration expires or connection fails
          connection_runtime_loop(socket, conn_id, opts, stats_agent, end_time)

          Agent.update(stats_agent, fn stats ->
            %{stats | connections_active: stats.connections_active - 1}
          end)

        {:error, reason} ->
          Agent.update(stats_agent, fn stats ->
            %{stats | connections_failed: stats.connections_failed + 1}
          end)

          if opts.verbose do
            IO.puts("[#{conn_id}] Connection failed: #{inspect(reason)}")
          end

          # Attempt reconnection if time allows
          current_time = System.monotonic_time(:second)
          if current_time < end_time do
            :timer.sleep(@reconnect_delay)
            Agent.update(stats_agent, fn stats ->
              %{stats | reconnections: stats.reconnections + 1}
            end)
            connection_loop(conn_id, opts, stats_agent, attempt + 1)
          end
      end

    rescue
      error ->
        Agent.update(stats_agent, fn stats ->
          %{stats | connections_failed: stats.connections_failed + 1}
        end)

        if opts.verbose do
          IO.puts("[#{conn_id}] Connection error: #{inspect(error)}")
        end
    end

    # Return final stats for this connection
    Agent.get(stats_agent, & &1)
  end

  defp establish_websocket_connection(conn_id, opts, stats_agent) do
    # Simulate WebSocket connection establishment
    # In a real implementation, this would use a WebSocket client library

    try do
      # Parse URL
      uri = URI.parse(opts.url)
      host = uri.host
      port = uri.port || if uri.scheme == "wss", do: 443, else: 80
      path = uri.path || "/"

      # Simulate connection attempt with TCP
      socket_opts = [:binary, active: false, packet: :raw]

      case :gen_tcp.connect(String.to_charlist(host), port, socket_opts, 5000) do
        {:ok, socket} ->
          # Simulate WebSocket handshake
          handshake_data = """
          GET #{path} HTTP/1.1\r
          Host: #{host}\r
          Upgrade: websocket\r
          Connection: Upgrade\r
          Sec-WebSocket-Key: ***REMOVED***\r
          Sec-WebSocket-Version: 13\r
          \r
          """

          case :gen_tcp.send(socket, handshake_data) do
            :ok ->
              # Wait for handshake response
              case :gen_tcp.recv(socket, 0, 5000) do
                {:ok, response} ->
                  if String.contains?(response, "101 Switching Protocols") do
                    {:ok, socket}
                  else
                    :gen_tcp.close(socket)
                    {:error, :handshake_failed}
                  end
                {:error, reason} ->
                  :gen_tcp.close(socket)
                  {:error, reason}
              end
            {:error, reason} ->
              :gen_tcp.close(socket)
              {:error, reason}
          end

        {:error, reason} ->
          {:error, reason}
      end

    rescue
      error -> {:error, error}
    end
  end

  defp connection_runtime_loop(socket, conn_id, opts, stats_agent, end_time) do
    # Set socket to active mode for receiving
    :inet.setopts(socket, active: true)

    message_timer = schedule_next_message()

    runtime_loop(socket, conn_id, opts, stats_agent, end_time, message_timer)
  end

  defp runtime_loop(socket, conn_id, opts, stats_agent, end_time, message_timer) do
    current_time = System.monotonic_time(:second)

    if current_time >= end_time do
      :gen_tcp.close(socket)
      if message_timer, do: Process.cancel_timer(message_timer)
      :ok
    else
      receive do
        {:tcp, ^socket, data} ->
          Agent.update(stats_agent, fn stats ->
            %{stats | messages_received: stats.messages_received + 1}
          end)

          if opts.verbose do
            IO.puts("[#{conn_id}] Received: #{byte_size(data)} bytes")
          end

          runtime_loop(socket, conn_id, opts, stats_agent, end_time, message_timer)

        {:tcp_closed, ^socket} ->
          if opts.verbose do
            IO.puts("[#{conn_id}] Connection closed by server")
          end
          if message_timer, do: Process.cancel_timer(message_timer)
          :connection_closed

        {:tcp_error, ^socket, reason} ->
          if opts.verbose do
            IO.puts("[#{conn_id}] Connection error: #{reason}")
          end
          if message_timer, do: Process.cancel_timer(message_timer)
          {:error, reason}

        :send_message ->
          # Send periodic message to keep connection alive
          message = create_websocket_message(conn_id)

          case :gen_tcp.send(socket, message) do
            :ok ->
              Agent.update(stats_agent, fn stats ->
                %{stats | messages_sent: stats.messages_sent + 1}
              end)

              if opts.verbose do
                IO.puts("[#{conn_id}] Sent ping message")
              end

            {:error, reason} ->
              if opts.verbose do
                IO.puts("[#{conn_id}] Send error: #{reason}")
              end
              if message_timer, do: Process.cancel_timer(message_timer)
              :gen_tcp.close(socket)
              return {:error, reason}
          end

          new_timer = schedule_next_message()
          runtime_loop(socket, conn_id, opts, stats_agent, end_time, new_timer)

      after 1000 ->
        # Timeout - check if connection is still alive
        case :inet.getstat(socket) do
          {:ok, _stats} ->
            runtime_loop(socket, conn_id, opts, stats_agent, end_time, message_timer)
          {:error, reason} ->
            if opts.verbose do
              IO.puts("[#{conn_id}] Socket error: #{reason}")
            end
            if message_timer, do: Process.cancel_timer(message_timer)
            {:error, reason}
        end
      end
    end
  end

  defp schedule_next_message do
    Process.send_after(self(), :send_message, @default_message_interval)
  end

  defp create_websocket_message(conn_id) do
    # Create a WebSocket frame (simplified)
    # In production, this would be properly formatted WebSocket frame
    payload = Jason.encode!(%{
      type: "ping",
      connection_id: conn_id,
      timestamp: System.os_time(:millisecond)
    })

    # Simple WebSocket text frame (opcode 0x1)
    payload_length = byte_size(payload)

    if payload_length < 126 do
      <<0x81, payload_length::8, payload::binary>>
    else
      <<0x81, 126::8, payload_length::16, payload::binary>>
    end
  end

  defp monitor_connections(connection_tasks, opts, initial_stats) do
    IO.puts("📊 Monitoring connections for #{opts.duration} seconds...")

    start_time = System.monotonic_time(:second)

    # Print periodic status updates
    spawn(fn ->
      monitor_status_loop(start_time, opts.duration, opts.verbose)
    end)

    # Wait for all connections to complete
    results = Task.await_many(connection_tasks, (opts.duration + 30) * 1000)

    # Aggregate statistics from all connections
    final_stats = Enum.reduce(results, initial_stats, fn result, acc ->
      %{
        connections_started: acc.connections_started + result.connections_started,
        connections_active: acc.connections_active + result.connections_active,
        connections_failed: acc.connections_failed + result.connections_failed,
        messages_sent: acc.messages_sent + result.messages_sent,
        messages_received: acc.messages_received + result.messages_received,
        reconnections: acc.reconnections + result.reconnections,
        start_time: acc.start_time
      }
    end)

    final_stats
  end

  defp monitor_status_loop(start_time, duration, verbose) do
    current_time = System.monotonic_time(:second)
    elapsed = current_time - start_time

    if elapsed < duration do
      remaining = duration - elapsed

      if verbose do
        IO.puts("[STATUS] #{remaining}s remaining...")
      end

      :timer.sleep(10_000)  # Status update every 10 seconds
      monitor_status_loop(start_time, duration, verbose)
    end
  end

  defp generate_stability_report(stats, opts) do
    duration = System.monotonic_time(:second) - stats.start_time

    IO.puts("")
    IO.puts("📋 WebSocket Stability Test Report")
    IO.puts("=" |> String.duplicate(50))
    IO.puts("Test Duration:        #{duration}s")
    IO.puts("Target Connections:   #{opts.connections}")
    IO.puts("")

    IO.puts("Connection Statistics:")
    IO.puts("  Started:            #{stats.connections_started}")
    IO.puts("  Failed:             #{stats.connections_failed}")
    IO.puts("  Reconnections:      #{stats.reconnections}")

    success_rate = if stats.connections_started > 0 do
      (stats.connections_started - stats.connections_failed) / stats.connections_started * 100
    else
      0
    end
    IO.puts("  Success Rate:       #{Float.round(success_rate, 2)}%")
    IO.puts("")

    IO.puts("Message Statistics:")
    IO.puts("  Sent:               #{stats.messages_sent}")
    IO.puts("  Received:           #{stats.messages_received}")

    message_rate = if stats.messages_sent > 0 do
      stats.messages_received / stats.messages_sent * 100
    else
      0
    end
    IO.puts("  Message Success:    #{Float.round(message_rate, 2)}%")
    IO.puts("")

    # Save detailed report
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    report_file = "/tmp/websocket-stability-#{timestamp}.json"

    report_data = %{
      timestamp: timestamp,
      test_config: opts,
      duration: duration,
      statistics: stats,
      success_rate: success_rate,
      message_rate: message_rate
    }

    File.write!(report_file, Jason.encode!(report_data, pretty: true))
    IO.puts("Detailed report saved: #{report_file}")
    IO.puts("")

    # Determine test result
    cond do
      success_rate < 80 ->
        IO.puts("❌ STABILITY TEST FAILED - Connection success rate too low (#{Float.round(success_rate, 1)}%)")

      message_rate < 80 ->
        IO.puts("❌ STABILITY TEST FAILED - Message success rate too low (#{Float.round(message_rate, 1)}%)")

      stats.reconnections > stats.connections_started * 0.5 ->
        IO.puts("⚠️ STABILITY TEST WARNING - High reconnection rate (#{stats.reconnections} reconnections)")
        IO.puts("✅ Test passed with warnings")

      true ->
        IO.puts("✅ STABILITY TEST PASSED - All connections stable")
    end

    stats
  end
end

# Add Jason dependency inline for JSON encoding
defmodule Jason do
  def encode!(data, _opts \\ []) do
    # Simple JSON encoder for basic data structures
    encode_value(data)
  end

  defp encode_value(nil), do: "null"
  defp encode_value(true), do: "true"
  defp encode_value(false), do: "false"
  defp encode_value(num) when is_number(num), do: to_string(num)
  defp encode_value(str) when is_binary(str), do: "\"#{escape_string(str)}\""
  defp encode_value(atom) when is_atom(atom), do: "\"#{escape_string(to_string(atom))}\""

  defp encode_value(list) when is_list(list) do
    items = Enum.map(list, &encode_value/1)
    "[#{Enum.join(items, ",")}]"
  end

  defp encode_value(map) when is_map(map) do
    pairs = Enum.map(map, fn {k, v} ->
      "#{encode_value(to_string(k))}:#{encode_value(v)}"
    end)
    "{#{Enum.join(pairs, ",")}}"
  end

  defp escape_string(str) do
    str
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
    |> String.replace("\r", "\\r")
    |> String.replace("\t", "\\t")
  end
end

# Run the script if called directly
if System.argv() |> List.first() != "--no-run" do
  WebSocketStabilityTest.main(System.argv())
end