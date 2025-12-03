# Memory Profiling and Leak Detection for CER Platform
# Analyzes memory usage patterns and detects potential leaks

defmodule MemoryProfile do
  @moduledoc """
  Memory profiling suite for CER platform.

  Analyzes:
  - Heap usage over time
  - Process memory consumption
  - ETS table growth
  - Binary reference leaks
  - Atom table growth
  - Message queue buildup
  """

  require Logger

  def run do
    Logger.info("""
    =====================================
    CER Platform Memory Profile
    =====================================
    Start time: #{DateTime.utc_now()}
    Initial memory: #{format_bytes(:erlang.memory(:total))}
    =====================================
    """)

    # Ensure application is started
    {:ok, _} = Application.ensure_all_started(:prismatic_cer)

    # Run profiling suites
    profile_baseline()
    profile_cache_growth()
    profile_process_memory()
    profile_binary_leaks()
    profile_atom_table()
    profile_message_queues()
    profile_under_load()
    detect_memory_leaks()

    # Generate comprehensive report
    generate_memory_report()
  end

  # Establish baseline memory usage
  defp profile_baseline do
    Logger.info("\n=== Baseline Memory Profile ===")

    # Force garbage collection
    :erlang.garbage_collect()

    # Capture baseline metrics
    baseline = capture_memory_snapshot("baseline")

    Logger.info("Memory Categories:")
    Enum.each(baseline, fn {category, bytes} ->
      Logger.info("  #{category}: #{format_bytes(bytes)}")
    end)

    # Save baseline for comparison
    :persistent_term.put(:memory_baseline, baseline)
  end

  # Profile ETS cache growth patterns
  defp profile_cache_growth do
    Logger.info("\n=== Cache Growth Profile ===")

    # Monitor cache tables
    cache_tables = [
      :cer_cache,
      :cer_screening,
      :cer_vetting,
      :cer_risk,
      :cer_monitoring
    ]

    initial_sizes = Enum.map(cache_tables, fn table ->
      info = :ets.info(table)
      {table, Keyword.get(info, :size, 0), Keyword.get(info, :memory, 0)}
    end)

    Logger.info("Initial cache sizes:")
    Enum.each(initial_sizes, fn {table, size, memory} ->
      Logger.info("  #{table}: #{size} entries, #{format_bytes(memory * :erlang.system_info(:wordsize))}")
    end)

    # Simulate cache growth
    Logger.info("\nSimulating cache growth...")

    Enum.each(1..1000, fn i ->
      # Add screening results
      PrismaticCer.Cache.put(:cer_screening, "employee_#{i}", %{
        name: "Test Employee #{i}",
        risk_score: :rand.uniform(),
        findings: Enum.map(1..10, fn j -> %{id: j, type: :test} end),
        timestamp: DateTime.utc_now()
      })

      # Add vetting results
      PrismaticCer.Cache.put(:cer_vetting, "supplier_#{i}", %{
        ico: "#{10_000_000 + i}",
        beneficial_owners: Enum.map(1..5, fn j -> %{name: "Owner #{j}", share: 20.0} end),
        financial_data: %{revenue: 1_000_000 * i, employees: i * 10},
        timestamp: DateTime.utc_now()
      })

      # Add risk assessments
      PrismaticCer.Cache.put(:cer_risk, "risk_#{i}", %{
        entity_id: "#{i}",
        score: :rand.uniform(),
        factors: Enum.map(1..20, fn j -> %{factor: "F#{j}", weight: :rand.uniform()} end),
        timestamp: DateTime.utc_now()
      })

      # Log progress every 100 entries
      if rem(i, 100) == 0 do
        memory_usage = :erlang.memory(:ets)
        Logger.info("  Added #{i} entries, ETS memory: #{format_bytes(memory_usage)}")
      end
    end)

    # Final cache sizes
    final_sizes = Enum.map(cache_tables, fn table ->
      info = :ets.info(table)
      {table, Keyword.get(info, :size, 0), Keyword.get(info, :memory, 0)}
    end)

    Logger.info("\nFinal cache sizes:")
    Enum.each(Enum.zip(initial_sizes, final_sizes), fn {{table, init_size, init_mem}, {_, final_size, final_mem}} ->
      size_growth = final_size - init_size
      mem_growth = (final_mem - init_mem) * :erlang.system_info(:wordsize)

      Logger.info("  #{table}: +#{size_growth} entries, +#{format_bytes(mem_growth)} memory")
    end)

    # Test cache cleanup
    Logger.info("\nTesting cache TTL cleanup...")
    Enum.each(cache_tables, fn table ->
      PrismaticCer.Cache.cleanup_expired(table)
    end)

    post_cleanup = :erlang.memory(:ets)
    Logger.info("ETS memory after cleanup: #{format_bytes(post_cleanup)}")
  end

  # Profile process memory consumption
  defp profile_process_memory do
    Logger.info("\n=== Process Memory Profile ===")

    # Get all processes
    processes = Process.list()
    process_count = length(processes)

    # Analyze process memory
    process_info = Enum.map(processes, fn pid ->
      case Process.info(pid, [:memory, :registered_name, :current_function, :message_queue_len]) do
        nil -> nil
        info ->
          %{
            pid: pid,
            name: Keyword.get(info, :registered_name),
            memory: Keyword.get(info, :memory),
            function: Keyword.get(info, :current_function),
            queue_len: Keyword.get(info, :message_queue_len)
          }
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.memory, :desc)

    # Report top memory consumers
    Logger.info("Total processes: #{process_count}")
    Logger.info("\nTop 10 memory consumers:")

    process_info
    |> Enum.take(10)
    |> Enum.each(fn proc ->
      name = proc.name || inspect(proc.pid)
      Logger.info("  #{name}: #{format_bytes(proc.memory)} (queue: #{proc.queue_len})")
    end)

    # Analyze by process type
    grouped = Enum.group_by(process_info, fn proc ->
      case proc.name do
        nil -> :anonymous
        name when is_atom(name) ->
          cond do
            String.contains?(Atom.to_string(name), "supervisor") -> :supervisors
            String.contains?(Atom.to_string(name), "worker") -> :workers
            String.contains?(Atom.to_string(name), "cache") -> :cache
            String.contains?(Atom.to_string(name), "monitor") -> :monitoring
            true -> :named_other
          end
      end
    end)

    Logger.info("\nMemory by process type:")
    Enum.each(grouped, fn {type, procs} ->
      total = Enum.sum(Enum.map(procs, & &1.memory))
      count = length(procs)
      avg = if count > 0, do: div(total, count), else: 0

      Logger.info("  #{type}: #{count} processes, #{format_bytes(total)} total, #{format_bytes(avg)} avg")
    end)
  end

  # Profile binary reference leaks
  defp profile_binary_leaks do
    Logger.info("\n=== Binary Memory Profile ===")

    initial_binary = :erlang.memory(:binary)
    Logger.info("Initial binary memory: #{format_bytes(initial_binary)}")

    # Create binaries that might leak
    Logger.info("\nCreating test binaries...")

    # Scenario 1: Large binaries in processes
    spawn(fn ->
      large_binary = :binary.copy(<<0>>, 1_000_000)  # 1MB
      Process.sleep(100)
      # Binary should be released after process dies
    end)

    # Scenario 2: Binaries in ETS
    Enum.each(1..100, fn i ->
      binary = :binary.copy(<<"test">>, 1000)  # ~4KB
      PrismaticCer.Cache.put(:cer_cache, "binary_#{i}", binary)
    end)

    # Scenario 3: Substring references
    large_string = String.duplicate("x", 1_000_000)
    substrings = Enum.map(1..100, fn i ->
      String.slice(large_string, i, 100)
    end)

    Process.sleep(200)
    :erlang.garbage_collect()

    mid_binary = :erlang.memory(:binary)
    Logger.info("Binary memory after creation: #{format_bytes(mid_binary)} (+#{format_bytes(mid_binary - initial_binary)})")

    # Clean up
    Enum.each(1..100, fn i ->
      PrismaticCer.Cache.delete(:cer_cache, "binary_#{i}")
    end)

    :erlang.garbage_collect()
    Process.sleep(100)

    final_binary = :erlang.memory(:binary)
    Logger.info("Binary memory after cleanup: #{format_bytes(final_binary)}")

    if final_binary > initial_binary * 1.1 do
      Logger.warning("Potential binary leak detected! Memory not fully released.")
      analyze_binary_references()
    end
  end

  # Profile atom table growth
  defp profile_atom_table do
    Logger.info("\n=== Atom Table Profile ===")

    initial_atoms = :erlang.system_info(:atom_count)
    atom_limit = :erlang.system_info(:atom_limit)

    Logger.info("Initial atom count: #{initial_atoms}/#{atom_limit} (#{Float.round(initial_atoms / atom_limit * 100, 2)}%)")

    # Monitor atom creation (should not create new atoms in production)
    suspicious_modules = [
      PrismaticCer,
      PrismaticCer.Screening,
      PrismaticCer.Vetting,
      PrismaticCer.Risk
    ]

    # Check for String.to_atom usage
    Logger.info("\nChecking for dangerous atom creation patterns...")

    # Simulate some operations that might create atoms
    Enum.each(1..100, fn i ->
      # Safe operations - using existing atoms
      _result = PrismaticCer.assess_risk("test_#{i}", :supplier)
    end)

    final_atoms = :erlang.system_info(:atom_count)
    new_atoms = final_atoms - initial_atoms

    Logger.info("Final atom count: #{final_atoms}/#{atom_limit}")
    Logger.info("New atoms created: #{new_atoms}")

    if new_atoms > 10 do
      Logger.warning("Excessive atom creation detected! #{new_atoms} new atoms created.")
      Logger.warning("This could lead to atom table exhaustion in production.")
    end
  end

  # Profile message queue buildup
  defp profile_message_queues do
    Logger.info("\n=== Message Queue Profile ===")

    # Monitor GenServer mailboxes
    monitored_processes = [
      PrismaticCer.Cache,
      PrismaticCer.Monitoring.Supervisor
    ]

    Logger.info("Monitoring message queues...")

    # Create load on processes
    tasks = Enum.map(1..1000, fn i ->
      Task.async(fn ->
        PrismaticCer.Cache.get(:cer_cache, "test_#{i}")
      end)
    end)

    # Check queue lengths while under load
    Enum.each(1..5, fn iteration ->
      Process.sleep(100)

      queue_info = Enum.map(Process.list(), fn pid ->
        case Process.info(pid, [:message_queue_len, :registered_name]) do
          nil -> nil
          info ->
            queue_len = Keyword.get(info, :message_queue_len, 0)
            if queue_len > 10 do
              %{
                pid: pid,
                name: Keyword.get(info, :registered_name),
                queue_len: queue_len
              }
            end
        end
      end)
      |> Enum.reject(&is_nil/1)

      if length(queue_info) > 0 do
        Logger.info("\nIteration #{iteration} - Processes with queues > 10:")
        Enum.each(queue_info, fn proc ->
          name = proc.name || inspect(proc.pid)
          Logger.info("  #{name}: #{proc.queue_len} messages")
        end)
      end
    end)

    # Wait for tasks to complete
    Task.await_many(tasks, 10_000)

    Logger.info("\nMessage queue test complete")
  end

  # Profile under realistic load
  defp profile_under_load do
    Logger.info("\n=== Memory Profile Under Load ===")

    # Capture initial state
    initial = capture_memory_snapshot("pre_load")

    # Generate load
    Logger.info("Generating realistic load...")

    # Concurrent operations
    tasks = Enum.map(1..100, fn i ->
      Task.async(fn ->
        # Mix of operations
        case rem(i, 3) do
          0 ->
            PrismaticCer.screen_employee(%{
              name: "Employee #{i}",
              birth_date: ~D[1990-01-01]
            })

          1 ->
            PrismaticCer.vet_supplier("#{10_000_000 + i}")

          2 ->
            PrismaticCer.assess_risk("#{10_000_000 + i}", :supplier)
        end
      end)
    end)

    # Monitor memory during load
    memory_samples = Enum.map(1..10, fn sample ->
      Process.sleep(500)
      {sample, :erlang.memory(:total)}
    end)

    # Wait for completion
    Task.await_many(tasks, 30_000)

    # Final measurement
    final = capture_memory_snapshot("post_load")

    # Report
    Logger.info("\nMemory growth under load:")
    Logger.info("  Initial: #{format_bytes(initial.total)}")

    Enum.each(memory_samples, fn {sample, memory} ->
      growth = memory - initial.total
      Logger.info("  Sample #{sample}: #{format_bytes(memory)} (+#{format_bytes(growth)})")
    end)

    Logger.info("  Final: #{format_bytes(final.total)} (+#{format_bytes(final.total - initial.total)})")

    # Check for concerning growth
    growth_percent = (final.total - initial.total) / initial.total * 100

    if growth_percent > 50 do
      Logger.warning("Significant memory growth detected: #{Float.round(growth_percent, 1)}%")
      analyze_memory_growth(initial, final)
    end
  end

  # Detect memory leaks
  defp detect_memory_leaks do
    Logger.info("\n=== Memory Leak Detection ===")

    Logger.info("Running leak detection scenario...")

    # Capture baseline
    :erlang.garbage_collect()
    baseline = :erlang.memory(:total)

    # Run operations that should not leak
    Enum.each(1..10, fn iteration ->
      Logger.info("  Iteration #{iteration}/10...")

      # Operations that allocate and should release memory
      Enum.each(1..100, fn i ->
        # Create and discard data
        _result = PrismaticCer.screen_employee(%{
          name: "Temp Employee #{i}",
          birth_date: ~D[1990-01-01]
        })

        # Create temporary cache entries
        key = "leak_test_#{i}"
        PrismaticCer.Cache.put(:cer_cache, key, %{data: String.duplicate("x", 1000)})
        PrismaticCer.Cache.delete(:cer_cache, key)
      end)

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      # Check memory
      current = :erlang.memory(:total)
      growth = current - baseline

      if growth > 10_000_000 do  # 10MB threshold
        Logger.warning("  Potential leak: #{format_bytes(growth)} growth")
      end
    end)

    # Final check
    :erlang.garbage_collect()
    Process.sleep(500)
    final = :erlang.memory(:total)
    total_growth = final - baseline

    Logger.info("\nLeak detection complete:")
    Logger.info("  Baseline: #{format_bytes(baseline)}")
    Logger.info("  Final: #{format_bytes(final)}")
    Logger.info("  Growth: #{format_bytes(total_growth)}")

    if total_growth > 50_000_000 do  # 50MB threshold
      Logger.error("MEMORY LEAK DETECTED! #{format_bytes(total_growth)} unrecovered memory")
      generate_heap_dump()
    else
      Logger.info("  ✅ No significant leaks detected")
    end
  end

  # Helper Functions

  defp capture_memory_snapshot(label) do
    memory_categories = [
      :total,
      :processes,
      :processes_used,
      :system,
      :atom,
      :atom_used,
      :binary,
      :code,
      :ets
    ]

    snapshot = Enum.map(memory_categories, fn cat ->
      {cat, :erlang.memory(cat)}
    end)
    |> Map.new()

    Map.put(snapshot, :label, label)
  end

  defp analyze_binary_references do
    Logger.info("\nAnalyzing binary references...")

    # Check for large binaries
    :erlang.system_info(:binary)
    |> Enum.filter(fn {_id, size, _refs} -> size > 100_000 end)  # > 100KB
    |> Enum.take(10)
    |> Enum.each(fn {id, size, refs} ->
      Logger.info("  Binary #{inspect(id)}: #{format_bytes(size)}, #{refs} refs")
    end)
  end

  defp analyze_memory_growth(initial, final) do
    Logger.info("\nMemory growth analysis:")

    categories = [:processes, :binary, :ets, :atom]

    Enum.each(categories, fn cat ->
      initial_val = Map.get(initial, cat, 0)
      final_val = Map.get(final, cat, 0)
      growth = final_val - initial_val

      if growth > 0 do
        percent = Float.round(growth / initial_val * 100, 1)
        Logger.info("  #{cat}: +#{format_bytes(growth)} (#{percent}%)")
      end
    end)
  end

  defp generate_heap_dump do
    Logger.info("\nGenerating heap dump...")

    filename = "benchmark/results/heap_dump_#{DateTime.to_unix(DateTime.utc_now())}.txt"

    # Collect process info
    process_info = Process.list()
    |> Enum.map(fn pid ->
      Process.info(pid, [
        :registered_name,
        :memory,
        :heap_size,
        :stack_size,
        :message_queue_len,
        :current_function
      ])
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(&Keyword.get(&1, :memory, 0), :desc)
    |> Enum.take(50)

    # Write dump
    content = """
    Heap Dump - #{DateTime.utc_now()}
    =====================================

    Top 50 Processes by Memory:
    #{inspect(process_info, pretty: true, limit: :infinity)}

    System Info:
    #{inspect(:erlang.system_info(:allocated_areas), pretty: true)}

    Memory Stats:
    #{inspect(:erlang.memory(), pretty: true)}
    """

    File.write!(filename, content)
    Logger.info("Heap dump saved to #{filename}")
  end

  defp generate_memory_report do
    Logger.info("\n=== Memory Profile Report ===")

    report = """
    =====================================
    CER Platform Memory Profile Report
    =====================================
    Generated: #{DateTime.utc_now()}

    Current Memory Usage:
    #{format_memory_table(:erlang.memory())}

    ETS Tables:
    #{format_ets_tables()}

    Process Statistics:
    - Total processes: #{length(Process.list())}
    - Total memory: #{format_bytes(:erlang.memory(:processes))}

    Atom Table:
    - Count: #{:erlang.system_info(:atom_count)}/#{:erlang.system_info(:atom_limit)}
    - Usage: #{Float.round(:erlang.system_info(:atom_count) / :erlang.system_info(:atom_limit) * 100, 2)}%

    Recommendations:
    1. Monitor ETS cache growth and implement size limits
    2. Use binary references carefully to avoid leaks
    3. Implement process memory limits for workers
    4. Regular garbage collection for long-running processes
    5. Monitor atom table usage in production
    """

    File.write!("benchmark/results/memory_profile_#{DateTime.to_unix(DateTime.utc_now())}.txt", report)
    Logger.info(report)
  end

  defp format_memory_table(memory_data) when is_list(memory_data) do
    memory_data
    |> Enum.map(fn {category, bytes} ->
      "  #{String.pad_trailing(Atom.to_string(category), 15)} #{format_bytes(bytes)}"
    end)
    |> Enum.join("\n")
  end

  defp format_ets_tables do
    [:cer_cache, :cer_screening, :cer_vetting, :cer_risk, :cer_monitoring]
    |> Enum.map(fn table ->
      case :ets.info(table) do
        :undefined ->
          "  #{table}: not found"
        info ->
          size = Keyword.get(info, :size, 0)
          memory = Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize)
          "  #{String.pad_trailing(Atom.to_string(table), 20)} #{size} entries, #{format_bytes(memory)}"
      end
    end)
    |> Enum.join("\n")
  end

  defp format_bytes(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_bytes(bytes) when bytes < 1024 * 1024 do
    "#{Float.round(bytes / 1024, 2)} KB"
  end
  defp format_bytes(bytes) when bytes < 1024 * 1024 * 1024 do
    "#{Float.round(bytes / (1024 * 1024), 2)} MB"
  end
  defp format_bytes(bytes) do
    "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"
  end
end

# Run memory profile
MemoryProfile.run()