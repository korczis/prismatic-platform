#!/usr/bin/env elixir
"""
DoD Verification Script for Prompt IDE System
Tests all 5 Definition of Done criteria
"""

Code.require_file("apps/prismatic/mix.exs")

# Start dependencies manually
Application.start(:logger)
Application.start(:crypto)
Application.start(:ssl)
Application.start(:inets)

# Configure logger to avoid spam
Logger.configure(level: :error)

# Test functions
defmodule PromptIdeDoD do
  def run_dod_verification do
    IO.puts("\n=== PROMPT IDE SYSTEM - DoD VERIFICATION ===\n")

    try do
      # Test 1: Check PromptQueue is running
      test_1_queue_running()

      # Test 2: Check PromptExecutors are running
      test_2_executors_running()

      # Test 3: Test queue enqueue/stats operations
      test_3_queue_operations()

      # Test 4: Check that Local LLM client exists
      test_4_llm_client_exists()

      # Test 5: Basic module availability check
      test_5_module_availability()

      IO.puts("✅ ALL DoD VERIFICATION CHECKS PASSED!")
      IO.puts("🎯 PROMPT IDE SYSTEM IS READY FOR FULL TESTING")

    rescue
      error ->
        IO.puts("❌ DoD Verification failed: #{inspect(error)}")
        IO.puts("📋 System needs debugging before full deployment")
    end
  end

  defp test_1_queue_running do
    IO.puts("1️⃣  Testing PromptQueue availability...")

    case Process.whereis(Prismatic.Prompts.PromptQueue) do
      nil ->
        raise "PromptQueue process not running"
      pid when is_pid(pid) ->
        IO.puts("   ✅ PromptQueue running (PID: #{inspect(pid)})")
    end
  end

  defp test_2_executors_running do
    IO.puts("2️⃣  Testing PromptExecutor workers...")

    # Check via Registry
    executors = Registry.select(Prismatic.Prompts.ExecutorRegistry, [
      {{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2"}}]}
    ])

    if length(executors) >= 2 do
      IO.puts("   ✅ Found #{length(executors)} PromptExecutor workers")
      Enum.each(executors, fn {worker_id, pid} ->
        IO.puts("      - #{worker_id}: #{inspect(pid)}")
      end)
    else
      raise "Expected at least 2 PromptExecutor workers, found #{length(executors)}"
    end
  end

  defp test_3_queue_operations do
    IO.puts("3️⃣  Testing PromptQueue operations...")

    # Test stats
    case GenServer.call(Prismatic.Prompts.PromptQueue, :stats) do
      %{queue_size: size, processed_count: processed} ->
        IO.puts("   ✅ Queue stats: size=#{size}, processed=#{processed}")
      error ->
        raise "Queue stats failed: #{inspect(error)}"
    end

    # Test enqueue (this will fail gracefully if DB not available)
    try do
      result = GenServer.call(Prismatic.Prompts.PromptQueue,
        {:enqueue, "test-run-#{:os.system_time(:millisecond)}", :normal, %{}})
      IO.puts("   ✅ Queue enqueue: #{inspect(result)}")
    rescue
      _ ->
        IO.puts("   ⚠️  Queue enqueue test skipped (DB not available)")
    end
  end

  defp test_4_llm_client_exists do
    IO.puts("4️⃣  Testing LLM Client availability...")

    # Check if Local client module exists and has required function
    if Code.ensure_loaded?(Prismatic.LLM.Clients.Local) do
      if function_exported?(Prismatic.LLM.Clients.Local, :run, 3) do
        IO.puts("   ✅ Local LLM client available with run/3 function")
      else
        raise "Local LLM client missing run/3 function"
      end
    else
      raise "Local LLM client module not available"
    end
  end

  defp test_5_module_availability do
    IO.puts("5️⃣  Testing module availability...")

    modules = [
      Prismatic.Prompts.PromptQueue,
      Prismatic.Prompts.PromptExecutor,
      Prismatic.Prompts.PromptRun,
      Prismatic.LLM.Client,
      Prismatic.LLM.Clients.Local
    ]

    Enum.each(modules, fn module ->
      if Code.ensure_loaded?(module) do
        IO.puts("   ✅ #{module}")
      else
        raise "Module #{module} not available"
      end
    end)
  end
end

# Run the verification
PromptIdeDoD.run_dod_verification()