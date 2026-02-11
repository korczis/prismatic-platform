# Prismatic Platform Startup Benchmark
# Usage: mix run scripts/benchmark_startup.exs

IO.puts("=== PRISMATIC PLATFORM STARTUP BENCHMARK ===")
IO.puts("Date: #{DateTime.utc_now() |> DateTime.to_iso8601()}\n")

# Phase 1: Measure per-app startup times
apps_to_start = [
  :prismatic_kernel,
  :prismatic_storage_core,
  :prismatic_core,
  :prismatic_storage,
  :prismatic_storage_ets,
  :prismatic_agents,
  :prismatic_osint_core,
  :prismatic_safety,
  :prismatic_claude,
  :prismatic_web,
  :sparkline,
  :app_ide
]

IO.puts("Phase 1: Per-app startup times")
IO.puts(String.duplicate("-", 70))

total_start = System.monotonic_time(:microsecond)

results =
  Enum.map(apps_to_start, fn app ->
    {time_us, result} =
      :timer.tc(fn ->
        Application.ensure_all_started(app)
      end)

    time_ms = div(time_us, 1000)

    status =
      case result do
        {:ok, started} -> "OK (#{length(started)} deps)"
        {:error, reason} -> "FAIL: #{inspect(reason)}"
      end

    IO.puts(
      "  #{String.pad_trailing(to_string(app), 35)} #{String.pad_leading(to_string(time_ms), 8)}ms  #{status}"
    )

    {app, time_us, result}
  end)

total_us = System.monotonic_time(:microsecond) - total_start
IO.puts(String.duplicate("-", 70))
IO.puts("  TOTAL#{String.pad_leading("#{div(total_us, 1000)}", 48)}ms")

# Phase 2: Memory snapshot
IO.puts("\nPhase 2: Memory Usage")
IO.puts(String.duplicate("-", 70))
mem = :erlang.memory()
IO.puts("  Total:     #{div(mem[:total], 1_048_576)}MB")
IO.puts("  Processes: #{div(mem[:processes], 1_048_576)}MB")
IO.puts("  ETS:       #{div(mem[:ets], 1_048_576)}MB")
IO.puts("  Atoms:     #{div(mem[:atom], 1_048_576)}MB")
IO.puts("  Binary:    #{div(mem[:binary], 1_048_576)}MB")
IO.puts("  Code:      #{div(mem[:code], 1_048_576)}MB")

# Phase 3: Process stats
IO.puts("\nPhase 3: Process Statistics")
IO.puts(String.duplicate("-", 70))
IO.puts("  Total processes: #{:erlang.system_info(:process_count)}")
IO.puts("  Schedulers:      #{:erlang.system_info(:schedulers_online)}")
IO.puts("  ETS tables:      #{length(:ets.all())}")
IO.puts("  Ports:           #{:erlang.system_info(:port_count)}")
IO.puts("  Atoms used:      #{:erlang.system_info(:atom_count)}")

# Phase 4: Running applications
running = Application.started_applications()
IO.puts("\nPhase 4: Running Applications (#{length(running)})")
IO.puts(String.duplicate("-", 70))

# Phase 5: Top memory consumers (processes)
IO.puts("\nPhase 5: Top 15 Memory-Consuming Processes")
IO.puts(String.duplicate("-", 70))

Process.list()
|> Enum.map(fn pid ->
  info = Process.info(pid, [:memory, :registered_name, :current_function, :message_queue_len])
  {pid, info}
end)
|> Enum.filter(fn {_, info} -> info != nil end)
|> Enum.sort_by(fn {_, info} -> info[:memory] end, :desc)
|> Enum.take(15)
|> Enum.each(fn {pid, info} ->
  name =
    case info[:registered_name] do
      [] -> inspect(pid)
      name -> to_string(name)
    end

  mem_kb = div(info[:memory], 1024)
  mq = info[:message_queue_len]

  IO.puts(
    "  #{String.pad_trailing(name, 45)} #{String.pad_leading("#{mem_kb}KB", 10)}  mq=#{mq}"
  )
end)

# Phase 6: ETS Table Analysis
IO.puts("\nPhase 6: Top 15 ETS Tables by Memory")
IO.puts(String.duplicate("-", 70))

:ets.all()
|> Enum.map(fn tab ->
  try do
    info = :ets.info(tab)
    {tab, info[:memory] * :erlang.system_info(:wordsize), info[:size], info[:name]}
  rescue
    _ -> {tab, 0, 0, tab}
  end
end)
|> Enum.sort_by(fn {_, mem, _, _} -> mem end, :desc)
|> Enum.take(15)
|> Enum.each(fn {_tab, mem, size, name} ->
  mem_kb = div(mem, 1024)

  IO.puts(
    "  #{String.pad_trailing(to_string(name), 45)} #{String.pad_leading("#{mem_kb}KB", 10)}  rows=#{size}"
  )
end)

IO.puts("\n=== BENCHMARK COMPLETE ===")
