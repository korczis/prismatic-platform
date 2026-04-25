defmodule PrismaticClaude.ResourceRegistryBenchmark do
  @moduledoc """
  Comprehensive benchmark suite for ResourceRegistry system performance testing.

  Covers:
  - ETS lookup performance
  - Search algorithm efficiency
  - File system scanning speed
  - Memory usage patterns
  - Concurrent access performance
  - Large dataset handling
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry
  alias PrismaticClaude.ResourceRegistry.{Loader, Parser}

  @temp_dir Path.join(System.tmp_dir!(), "resource_registry_benchmark")

  setup_all do
    # Create comprehensive test dataset
    create_benchmark_dataset()

    on_exit(fn ->
      if File.exists?(@temp_dir) do
        File.rm_rf!(@temp_dir)
      end
    end)

    :ok
  end

  setup do
    # Stop any existing registry
    case Process.whereis(ResourceRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    on_exit(fn ->
      case Process.whereis(ResourceRegistry) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end
    end)

    :ok
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "ETS lookup performance with large dataset" do
      # Change to benchmark directory
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        # Allow full scan to complete
        :timer.sleep(2000)

        # Warm up
        ResourceRegistry.lookup(:agent, "agent-1")

        # Benchmark lookup operations
        {lookup_time, _} =
          :timer.tc(fn ->
            for i <- 1..1000 do
              ResourceRegistry.lookup(:agent, "agent-#{rem(i, 100) + 1}")
            end
          end)

        lookup_time_ms = lookup_time / 1000
        avg_lookup_time = lookup_time_ms / 1000

        IO.puts("\n📊 ETS Lookup Performance:")
        IO.puts("  Total time for 1000 lookups: #{Float.round(lookup_time_ms, 2)}ms")
        IO.puts("  Average lookup time: #{Float.round(avg_lookup_time, 3)}ms")

        # Lookup should be very fast (sub-millisecond average)
        assert avg_lookup_time < 1.0
      after
        File.cd!(original_cwd)
      end
    end

    @tag :benchmark
    test "search algorithm performance" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(2000)

        # Test different search scenarios
        search_scenarios = [
          {"single_char", "a"},
          {"common_word", "agent"},
          {"specific_term", "orchestration"},
          {"rare_term", "xyz123"}
        ]

        for {scenario, query} <- search_scenarios do
          {search_time, results} =
            :timer.tc(fn ->
              ResourceRegistry.search(query, limit: 50)
            end)

          search_time_ms = search_time / 1000

          IO.puts("\n🔍 Search Performance - #{scenario}:")
          IO.puts("  Query: '#{query}'")
          IO.puts("  Results: #{length(results)}")
          IO.puts("  Time: #{Float.round(search_time_ms, 2)}ms")

          # Search should complete quickly even with large dataset
          assert search_time_ms < 100
        end
      after
        File.cd!(original_cwd)
      end
    end

    @tag :benchmark
    test "file system scanning performance" do
      # Benchmark directory scanning
      {scan_time, {:ok, result}} =
        :timer.tc(fn ->
          Loader.scan_directory(@temp_dir, :aiad)
        end)

      scan_time_ms = scan_time / 1000
      files_per_ms = result.total_loaded / scan_time_ms

      IO.puts("\n📁 File System Scanning Performance:")
      IO.puts("  Files scanned: #{result.total_loaded}")
      IO.puts("  Total time: #{Float.round(scan_time_ms, 2)}ms")
      IO.puts("  Files per ms: #{Float.round(files_per_ms, 2)}")
      IO.puts("  Errors: #{result.total_errors}")

      # Should scan files efficiently
      # At least 0.1 files per millisecond
      assert files_per_ms > 0.1
      # Complete within 5 seconds
      assert scan_time_ms < 5000
    end

    @tag :benchmark
    test "parsing performance with different content types" do
      content_types = [
        {"yaml_frontmatter", create_yaml_frontmatter_content()},
        {"json_content", create_json_content()},
        {"plain_markdown", create_markdown_content()},
        {"large_content", create_large_content()}
      ]

      for {type, content} <- content_types do
        {parse_time, result} =
          :timer.tc(fn ->
            for _ <- 1..100 do
              Parser.parse_metadata(content, :agent, "test.md")
            end
          end)

        parse_time_ms = parse_time / 1000
        avg_parse_time = parse_time_ms / 100

        IO.puts("\n📝 Parsing Performance - #{type}:")
        IO.puts("  Content size: #{byte_size(content)} bytes")
        IO.puts("  100 parses time: #{Float.round(parse_time_ms, 2)}ms")
        IO.puts("  Average parse time: #{Float.round(avg_parse_time, 3)}ms")

        # Parsing should be efficient
        # Less than 10ms per parse
        assert avg_parse_time < 10
        assert is_map(result)
      end
    end

    @tag :benchmark
    test "concurrent access performance" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(2000)

        # Test concurrent read operations
        num_tasks = 50
        operations_per_task = 20

        {concurrent_time, results} =
          :timer.tc(fn ->
            tasks =
              for i <- 1..num_tasks do
                Task.async(fn ->
                  for j <- 1..operations_per_task do
                    case rem(j, 4) do
                      0 -> ResourceRegistry.lookup(:agent, "agent-#{rem(i + j, 100) + 1}")
                      1 -> ResourceRegistry.search("test#{rem(i, 10)}")
                      2 -> ResourceRegistry.list(:agent, limit: 5)
                      3 -> ResourceRegistry.stats()
                    end
                  end
                end)
              end

            Task.await_many(tasks, 10_000)
          end)

        concurrent_time_ms = concurrent_time / 1000
        total_operations = num_tasks * operations_per_task
        ops_per_second = total_operations / (concurrent_time_ms / 1000)

        IO.puts("\n🔄 Concurrent Access Performance:")
        IO.puts("  Tasks: #{num_tasks}")
        IO.puts("  Operations per task: #{operations_per_task}")
        IO.puts("  Total operations: #{total_operations}")
        IO.puts("  Total time: #{Float.round(concurrent_time_ms, 2)}ms")
        IO.puts("  Operations per second: #{Float.round(ops_per_second, 2)}")

        # Should handle concurrent access efficiently
        # At least 100 ops per second
        assert ops_per_second > 100
        assert length(results) == num_tasks
      after
        File.cd!(original_cwd)
      end
    end

    @tag :benchmark
    test "memory usage with large dataset" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        # Measure memory before
        :erlang.garbage_collect()
        {memory_before, _} = :erlang.process_info(self(), :memory)

        start_supervised!(ResourceRegistry)
        :timer.sleep(2000)

        # Measure memory after loading
        :erlang.garbage_collect()
        {memory_after, _} = :erlang.process_info(self(), :memory)

        memory_diff = memory_after - memory_before
        memory_mb = memory_diff / (1024 * 1024)

        # Get registry stats for context
        stats = ResourceRegistry.stats()

        IO.puts("\n💾 Memory Usage Analysis:")
        IO.puts("  Memory before: #{Float.round(memory_before / (1024 * 1024), 2)} MB")
        IO.puts("  Memory after: #{Float.round(memory_after / (1024 * 1024), 2)} MB")
        IO.puts("  Memory increase: #{Float.round(memory_mb, 2)} MB")
        IO.puts("  Resources loaded: #{stats.total_resources}")

        if stats.total_resources > 0 do
          memory_per_resource = memory_diff / stats.total_resources
          IO.puts("  Memory per resource: #{Float.round(memory_per_resource / 1024, 2)} KB")
        end

        # Memory usage should be reasonable
        # Less than 100MB for test dataset
        assert memory_mb < 100
      after
        File.cd!(original_cwd)
      end
    end

    @tag :benchmark
    test "rescan performance and consistency" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(1000)

        # Initial scan
        stats_initial = ResourceRegistry.stats()

        # Benchmark rescan operations
        rescan_times =
          for _ <- 1..3 do
            {rescan_time, {:ok, result}} =
              :timer.tc(fn ->
                ResourceRegistry.rescan_sync()
              end)

            {rescan_time / 1000, result}
          end

        avg_rescan_time =
          rescan_times
          |> Enum.map(&elem(&1, 0))
          |> Enum.sum()
          |> Kernel./(length(rescan_times))

        IO.puts("\n🔄 Rescan Performance:")
        IO.puts("  Initial resources: #{stats_initial.total_resources}")
        IO.puts("  Rescan attempts: #{length(rescan_times)}")
        IO.puts("  Average rescan time: #{Float.round(avg_rescan_time, 2)}ms")

        for {{time, result}, i} <- Enum.with_index(rescan_times, 1) do
          IO.puts("  Rescan #{i}: #{Float.round(time, 2)}ms, #{result.loaded} resources")
        end

        # Rescans should be consistent and reasonably fast
        # Less than 2 seconds
        assert avg_rescan_time < 2000

        # All rescans should load same number of resources
        loaded_counts = Enum.map(rescan_times, fn {_, result} -> result.loaded end)
        # Allow minor variation
        assert Enum.uniq(loaded_counts) |> length() <= 2
      after
        File.cd!(original_cwd)
      end
    end

    @tag :benchmark
    test "large list operations performance" do
      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(2000)

        # Test listing with different limits
        limits = [10, 50, 100, 500]

        for limit <- limits do
          {list_time, results} =
            :timer.tc(fn ->
              ResourceRegistry.list(:agent, limit: limit)
            end)

          list_time_ms = list_time / 1000

          IO.puts("\n📋 List Performance - limit #{limit}:")
          IO.puts("  Results returned: #{length(results)}")
          IO.puts("  Time: #{Float.round(list_time_ms, 2)}ms")

          if results != [] do
            time_per_result = list_time_ms / length(results)
            IO.puts("  Time per result: #{Float.round(time_per_result, 3)}ms")
          end

          # List operations should be efficient
          # Less than 100ms
          assert list_time_ms < 100
          assert length(results) <= limit
        end
      after
        File.cd!(original_cwd)
      end
    end
  end

  # Helper functions for creating benchmark data

  defp create_benchmark_dataset do
    if File.exists?(@temp_dir) do
      File.rm_rf!(@temp_dir)
    end

    File.mkdir_p!(@temp_dir)

    # Create .aiad structure
    aiad_dir = Path.join(@temp_dir, ".aiad")
    create_agents_dataset(aiad_dir)
    create_commands_dataset(aiad_dir)
    create_policies_dataset(aiad_dir)
    create_workflows_dataset(aiad_dir)
    create_metadata_dataset(aiad_dir)

    # Create .claude structure
    claude_dir = Path.join(@temp_dir, ".claude")
    create_sessions_dataset(claude_dir)
  end

  defp create_agents_dataset(aiad_dir) do
    agents_dir = Path.join(aiad_dir, "agents")
    File.mkdir_p!(agents_dir)

    domains = ["orchestration", "osint", "security", "analysis", "testing"]
    capabilities = ["coordination", "intelligence", "monitoring", "analysis", "validation"]

    for i <- 1..100 do
      domain = Enum.random(domains)
      caps = Enum.take_random(capabilities, :rand.uniform(3) + 1)

      agent_content = """
      ---
      name: Agent #{i}
      version: #{:rand.uniform(3)}.#{:rand.uniform(9)}.#{:rand.uniform(9)}
      domain: #{domain}
      capabilities: #{inspect(caps)}
      agent_type: #{Enum.random(["specialist", "coordinator", "supreme"])}
      ---

      # Agent #{i}

      This is test agent #{i} for benchmarking purposes.

      ## Capabilities

      #{Enum.map_join(caps, "\n", &"- #{&1}")}

      ## Domain Expertise

      Specialized in #{domain} operations with advanced #{Enum.join(caps, " and ")} capabilities.

      ## Performance Characteristics

      - Response time: < #{:rand.uniform(100)}ms
      - Throughput: #{:rand.uniform(1000)} operations/second
      - Memory usage: #{:rand.uniform(50)}MB

      #{String.duplicate("Additional content for testing. ", :rand.uniform(20))}
      """

      File.write!(Path.join(agents_dir, "agent-#{i}.md"), agent_content)
    end
  end

  defp create_commands_dataset(aiad_dir) do
    commands_dir = Path.join(aiad_dir, "commands")
    File.mkdir_p!(commands_dir)

    command_types = ["orchestrate", "investigate", "analyze", "monitor", "validate"]

    for i <- 1..50 do
      cmd_type = Enum.random(command_types)

      command_content = """
      ---
      name: #{String.capitalize(cmd_type)} #{i}
      usage: #{cmd_type}#{i} [options] <target>
      domain: #{Enum.random(["orchestration", "osint", "security"])}
      ---

      # #{String.capitalize(cmd_type)} Command #{i}

      ## Usage

      ```bash
      #{cmd_type}#{i} --verbose --timeout=30 target_system
      ```

      ## Parameters

      - `target`: Target system to #{cmd_type}
      - `--verbose`: Enable verbose output
      - `--timeout`: Set operation timeout

      ## Examples

      ```bash
      #{cmd_type}#{i} --verbose production_system
      #{cmd_type}#{i} --timeout=60 staging_system
      ```

      #{String.duplicate("Command documentation content. ", :rand.uniform(15))}
      """

      File.write!(Path.join(commands_dir, "#{cmd_type}-#{i}.md"), command_content)
    end
  end

  defp create_policies_dataset(aiad_dir) do
    policies_dir = Path.join(aiad_dir, "policies")
    File.mkdir_p!(policies_dir)

    policy_types = ["security", "quality", "compliance", "performance"]

    for i <- 1..25 do
      policy_type = Enum.random(policy_types)

      policy_content = """
      ---
      name: #{String.capitalize(policy_type)} Policy #{i}
      enforcement: #{Enum.random(["strict", "moderate", "advisory"])}
      compliance: #{Enum.random(["GDPR", "SOC2", "ISO27001", "PCI-DSS"])}
      ---

      # #{String.capitalize(policy_type)} Policy #{i}

      ## Enforcement Level

      This policy is enforced at the #{Enum.random(["strict", "moderate", "advisory"])} level.

      ## Requirements

      1. All systems must comply with #{policy_type} standards
      2. Regular audits must be conducted
      3. Violations must be reported within 24 hours

      #{String.duplicate("Policy details and requirements. ", :rand.uniform(10))}
      """

      File.write!(Path.join(policies_dir, "#{policy_type}-policy-#{i}.md"), policy_content)
    end
  end

  defp create_workflows_dataset(aiad_dir) do
    workflows_dir = Path.join(aiad_dir, "workflows")
    File.mkdir_p!(workflows_dir)

    workflow_types = ["deployment", "security-scan", "backup", "monitoring"]

    for i <- 1..30 do
      workflow_type = Enum.random(workflow_types)

      if rem(i, 2) == 0 do
        # Create YAML workflow
        workflow_content = """
        name: #{String.capitalize(workflow_type)} Workflow #{i}
        triggers:
          - #{Enum.random(["push", "pull_request", "schedule", "manual"])}
          - #{Enum.random(["commit", "tag", "release"])}
        steps:
          - name: Step 1
            action: #{workflow_type}_prepare
          - name: Step 2
            action: #{workflow_type}_execute
          - name: Step 3
            action: #{workflow_type}_verify
        """

        File.write!(Path.join(workflows_dir, "#{workflow_type}-#{i}.yaml"), workflow_content)
      else
        # Create Markdown workflow
        workflow_content = """
        ---
        name: #{String.capitalize(workflow_type)} Workflow #{i}
        triggers: [#{Enum.random(["push", "pull_request", "schedule", "manual"])}, #{Enum.random(["commit", "tag"])}]
        ---

        # #{String.capitalize(workflow_type)} Workflow #{i}

        ## Trigger Conditions

        This workflow is triggered by push and pull request events.

        ## Steps

        1. Prepare #{workflow_type} environment
        2. Execute #{workflow_type} process
        3. Verify #{workflow_type} results
        4. Generate #{workflow_type} report

        #{String.duplicate("Workflow step details. ", :rand.uniform(8))}
        """

        File.write!(Path.join(workflows_dir, "#{workflow_type}-#{i}.md"), workflow_content)
      end
    end
  end

  defp create_metadata_dataset(aiad_dir) do
    # Create JSON config files
    for i <- 1..10 do
      config_content = %{
        version: "#{:rand.uniform(3)}.#{:rand.uniform(9)}.0",
        environment: Enum.random(["development", "staging", "production"]),
        features: Enum.take_random(["feature_a", "feature_b", "feature_c", "feature_d"], :rand.uniform(3)),
        settings: %{
          timeout: :rand.uniform(10_000),
          retries: :rand.uniform(5),
          debug: Enum.random([true, false])
        }
      }

      File.write!(Path.join(aiad_dir, "config-#{i}.json"), Jason.encode!(config_content, pretty: true))
    end

    # Create YAML config files
    for i <- 1..10 do
      yaml_content = """
      version: #{:rand.uniform(3)}.#{:rand.uniform(9)}.0
      environment: #{Enum.random(["development", "staging", "production"])}
      database:
        host: localhost
        port: #{5432 + :rand.uniform(100)}
        name: test_db_#{i}
      cache:
        enabled: #{Enum.random([true, false])}
        ttl: #{:rand.uniform(3600)}
      """

      File.write!(Path.join(aiad_dir, "database-#{i}.yaml"), yaml_content)
    end
  end

  defp create_sessions_dataset(claude_dir) do
    session_context_dir = Path.join(claude_dir, "session-context")
    File.mkdir_p!(session_context_dir)

    for i <- 1..20 do
      date = Date.add(Date.utc_today(), -:rand.uniform(30))
      date_str = Date.to_string(date)

      session_content = """
      # Session Context - #{date_str}

      ## Session ID
      session-#{i}-#{System.unique_integer([:positive])}

      ## Objectives
      - Complete benchmark dataset creation
      - Test ResourceRegistry performance
      - Validate #{:rand.uniform(5)} components

      ## Actions Taken
      - Created #{:rand.uniform(100)} test resources
      - Ran #{:rand.uniform(50)} performance tests
      - Verified #{:rand.uniform(20)} system components

      ## Key Decisions
      - Use ETS for in-memory storage
      - Implement hot-reload capabilities
      - Enable comprehensive telemetry

      ## Files Modified
      - lib/resource_registry.ex (#{:rand.uniform(500)} lines)
      - test/resource_registry_test.exs (#{:rand.uniform(300)} lines)
      - mix.exs (dependency updates)

      ## Platform Status
      - Quality Score: #{90 + :rand.uniform(10)}/100
      - Test Coverage: #{80 + :rand.uniform(20)}%
      - Performance: #{Enum.random(["Excellent", "Good", "Acceptable"])}

      #{String.duplicate("Session details and context. ", :rand.uniform(20))}
      """

      File.write!(Path.join(session_context_dir, "#{date_str}-benchmark-session-#{i}.md"), session_content)
    end
  end

  # Helper functions for different content types

  defp create_yaml_frontmatter_content do
    """
    ---
    name: Benchmark Agent
    version: 1.2.3
    domain: testing
    capabilities: [benchmarking, performance, analysis]
    settings:
      timeout: 5000
      retries: 3
    ---

    # Benchmark Agent

    This agent is used for performance testing and benchmarking operations.

    ## Performance Characteristics

    - High throughput processing
    - Low latency responses
    - Memory efficient operations
    """
  end

  defp create_json_content do
    Jason.encode!(
      %{
        name: "JSON Config",
        version: "2.1.0",
        performance: %{
          max_operations_per_second: 10_000,
          memory_limit_mb: 512,
          timeout_ms: 30_000
        },
        features: ["caching", "compression", "monitoring"],
        metadata: %{
          created_by: "benchmark_system",
          last_modified: DateTime.utc_now() |> DateTime.to_iso8601()
        }
      },
      pretty: true
    )
  end

  defp create_markdown_content do
    """
    # Performance Test Document

    This document contains benchmark-specific content for testing parsing performance.

    ## Section 1: Overview

    Performance testing is crucial for ensuring system reliability and scalability.

    ## Section 2: Metrics

    Key metrics to track:

    - Response time
    - Throughput
    - Memory usage
    - CPU utilization

    ## Section 3: Benchmarking Strategy

    Our benchmarking approach includes:

    1. Baseline measurement
    2. Load testing
    3. Stress testing
    4. Performance regression testing

    ## Section 4: Results Analysis

    Performance results should be analyzed for:

    - Trends over time
    - Bottleneck identification
    - Optimization opportunities
    - Scalability limits
    """
  end

  defp create_large_content do
    base_content = """
    ---
    name: Large Content Test
    version: 1.0.0
    size: large
    ---

    # Large Content Performance Test

    This content is designed to test parsing performance with large documents.

    """

    # Add repetitive content to make it large
    additional_content =
      for i <- 1..100 do
        """
        ## Section #{i}

        This is section #{i} of the large content test. It contains detailed information
        about performance testing, benchmarking methodologies, and system optimization
        techniques that are commonly used in software development and operations.

        ### Subsection #{i}.1

        Performance metrics are essential for understanding system behavior under various
        load conditions. Key indicators include response time, throughput, error rates,
        and resource utilization patterns.

        ### Subsection #{i}.2

        Benchmarking provides baseline measurements that help identify performance
        regressions and validate optimization efforts over time.

        """
      end

    base_content <> Enum.join(additional_content, "\n")
  end
end
