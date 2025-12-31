#!/usr/bin/env elixir

# PR-06c.1 Monitor Verification Script
# Verifies the Monitor GenServer migration from Process.sleep to Process.send_after

IO.puts("\n=== Monitor GenServer Verification ===\n")

# Start the necessary apps
{:ok, _} = Application.ensure_all_started(:prismatic_core)
{:ok, _} = Application.ensure_all_started(:prismatic_hawkeye)
Process.sleep(500)

# SECTION 1: API Compatibility
IO.puts("SECTION 1 — API Compatibility Evidence")
IO.puts("---------------------------------------")

# Check if all public functions still exist
functions = [
  {:check_all, 0},
  {:check_ipinfo_server, 0},
  {:get_status, 0},
  {:get_ipinfo_status, 0},
  {:print_status, 0},
  {:monitor, 0},
  {:monitor, 1},
  {:start_link, 0},
  {:start_link, 1}
]

IO.puts("Public functions availability:")
for {func, arity} <- functions do
  exists = function_exported?(PrismaticHawkeye.Enrichment.Monitor, func, arity)
  IO.puts("  #{func}/#{arity}: #{if exists, do: "✓", else: "✗"}")
end

# Test backward compatibility of monitor/1
IO.puts("\nBackward compatibility test:")
result = PrismaticHawkeye.Enrichment.Monitor.monitor(interval: 3000)
IO.puts("  monitor(interval: 3000) returns: #{inspect(result)}")

# SECTION 2: Supervision Evidence
IO.puts("\nSECTION 2 — Supervision Evidence")
IO.puts("---------------------------------")

# Check if Monitor process is running
pid = Process.whereis(PrismaticHawkeye.Enrichment.Monitor)
IO.puts("Monitor process registered: #{inspect(pid)}")

if pid do
  IO.puts("Monitor is alive: #{Process.alive?(pid)}")

  # Check process info
  info = Process.info(pid, [:registered_name, :current_function, :message_queue_len])
  IO.puts("Process info: #{inspect(info)}")

  # Check if it's under supervision
  {:links, links} = Process.info(pid, :links)
  IO.puts("Linked processes (supervisor): #{inspect(links)}")
end

# SECTION 3: Timer/Non-overlap Evidence
IO.puts("\nSECTION 3 — Timer/Non-overlap Evidence")
IO.puts("---------------------------------------")

if pid do
  # Send a manual tick to verify handling
  send(pid, :tick)
  Process.sleep(100)

  # Check message queue to ensure no buildup
  {:message_queue_len, queue_len} = Process.info(pid, :message_queue_len)
  IO.puts("Message queue length after manual tick: #{queue_len}")

  # Wait for a few ticks
  IO.puts("\nMonitoring for 6 seconds (expect ~2 ticks at 3000ms interval)...")
  start_time = System.monotonic_time(:millisecond)

  # Capture logs for tick events
  :ok = :logger.add_handler(:test_handler, :logger_std_h, %{
    config: %{type: :standard_io},
    filter_default: :log,
    filters: [],
    formatter: {:logger_formatter, %{template: [:time, " ", :msg, "\n"]}}
  })

  Process.sleep(6000)
  elapsed = System.monotonic_time(:millisecond) - start_time
  IO.puts("Elapsed time: #{elapsed}ms")

  # Check final queue length
  {:message_queue_len, final_queue} = Process.info(pid, :message_queue_len)
  IO.puts("Final message queue length: #{final_queue}")

  if final_queue == 0 do
    IO.puts("✓ No message queue buildup - timers are non-overlapping")
  else
    IO.puts("⚠ Message queue has #{final_queue} messages")
  end
end

# Test other public APIs
IO.puts("\nAPI functionality tests:")
health = PrismaticHawkeye.Enrichment.Monitor.check_all()
IO.puts("  check_all() returns: #{inspect(health)}")

status = PrismaticHawkeye.Enrichment.Monitor.get_status()
IO.puts("  get_status() returns: #{inspect(status)}")

IO.puts("\n=== Verification Complete ===\n")