# Only compile this module when Benchee is available (dev/test environments)
if Code.ensure_loaded?(Benchee) do
  # credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
  # Why: Benchmark module — stdout output is intentional.
  defmodule PrismaticWeb.LLM.Providers.OpenRouterBenchmarks do
    @moduledoc """
    Comprehensive performance benchmarks for OpenRouter adapter.

    This module provides extensive benchmarking capabilities for the OpenRouter
    adapter, measuring performance across various dimensions:

    - Token estimation performance across different model families
    - Message validation performance with varying message sizes
    - Configuration loading and validation performance
    - Memory usage patterns under different workloads
    - Concurrent request handling capabilities
    - Error handling performance overhead

    Note: Benchee dependency is required for these functions to work.
    This module is only compiled when Benchee is available (dev/test environments).

    ## Usage

    Run all benchmarks:
    ```bash
    mix run -e "PrismaticWeb.LLM.Providers.OpenRouterBenchmarks.run_all()"
    ```

    Run specific benchmark suites:
    ```bash
    # Token estimation performance
    mix run -e "PrismaticWeb.LLM.Providers.OpenRouterBenchmarks.benchmark_token_estimation()"

    # Message validation performance
    mix run -e "PrismaticWeb.LLM.Providers.OpenRouterBenchmarks.benchmark_message_validation()"

    # Configuration performance
    mix run -e "PrismaticWeb.LLM.Providers.OpenRouterBenchmarks.benchmark_configuration()"
    ```

    ## Benchmark Categories

    ### 1. Token Estimation Benchmarks
    - Performance across different model families (OpenAI, Anthropic, Google, Meta)
    - Scaling behavior with message count and content length
    - Memory efficiency of estimation algorithms

    ### 2. Message Validation Benchmarks
    - Validation performance for different message sizes
    - Batch validation performance
    - Error case handling performance

    ### 3. Configuration Benchmarks
    - Configuration loading from different sources
    - Validation performance for various config sizes
    - Cache hit/miss performance

    ### 4. Memory Usage Benchmarks
    - Memory allocation patterns during operation
    - Garbage collection impact
    - Memory efficiency under concurrent load

    ### 5. Error Handling Benchmarks
    - Error detection and classification performance
    - Error response generation overhead
    - Recovery mechanism performance

    ## Performance Targets

    Based on production requirements and comparison with other LLM adapters:

    - **Token Estimation**: <1ms for messages up to 1000 tokens
    - **Message Validation**: <0.1ms per message (up to 10KB content)
    - **Configuration Loading**: <5ms cold start, <0.1ms cached
    - **Memory Overhead**: <1MB baseline, <100KB per concurrent request
    - **Error Handling**: <10% overhead compared to success path
    """

    alias Benchee.Formatters.Console
    alias Benchee.Formatters.HTML
    alias PrismaticWeb.LLM.Providers.Behaviour
    alias PrismaticWeb.LLM.Providers.OpenRouterAdapter

    @doc """
    Run all benchmark suites with comprehensive reporting.
    """
    def run_all do
      IO.puts("""

      ================================================================================
      OpenRouter Adapter Performance Benchmarks
      ================================================================================

      Testing against production performance targets:
      - Token Estimation: <1ms for 1000-token messages
      - Message Validation: <0.1ms per message
      - Configuration: <5ms cold, <0.1ms cached
      - Memory: <1MB baseline + <100KB/request
      ================================================================================

      """)

      # Setup test environment
      setup_test_environment()

      # Run all benchmark suites
      benchmark_token_estimation()
      benchmark_message_validation()
      benchmark_configuration()
      benchmark_memory_usage()
      benchmark_error_handling()
      benchmark_concurrent_performance()

      IO.puts("""

      ================================================================================
      Benchmark Suite Complete
      ================================================================================
      """)
    end

    @doc """
    Benchmark token estimation performance across different models and content sizes.
    """
    def benchmark_token_estimation do
      IO.puts("\n📊 Token Estimation Performance Benchmarks\n")

      # Test data generation
      # ~50 chars
      small_message = generate_message(50)
      # ~500 chars
      medium_message = generate_message(500)
      # ~5KB
      large_message = generate_message(5000)
      # ~50KB
      xlarge_message = generate_message(50_000)

      _models = [
        "openai/gpt-4o",
        "anthropic/claude-3.5-sonnet",
        "google/gemini-pro",
        "meta-llama/llama-3.1-70b-instruct"
      ]

      # Benchmark different model families
      apply(Benchee, :run, [
        %{
          "OpenAI GPT-4o (small)" => fn ->
            OpenRouterAdapter.token_estimate([small_message], %{model: "openai/gpt-4o"})
          end,
          "OpenAI GPT-4o (medium)" => fn ->
            OpenRouterAdapter.token_estimate([medium_message], %{model: "openai/gpt-4o"})
          end,
          "OpenAI GPT-4o (large)" => fn ->
            OpenRouterAdapter.token_estimate([large_message], %{model: "openai/gpt-4o"})
          end,
          "OpenAI GPT-4o (xlarge)" => fn ->
            OpenRouterAdapter.token_estimate([xlarge_message], %{model: "openai/gpt-4o"})
          end,
          "Anthropic Claude (small)" => fn ->
            OpenRouterAdapter.token_estimate([small_message], %{model: "anthropic/claude-3.5-sonnet"})
          end,
          "Anthropic Claude (medium)" => fn ->
            OpenRouterAdapter.token_estimate([medium_message], %{model: "anthropic/claude-3.5-sonnet"})
          end,
          "Anthropic Claude (large)" => fn ->
            OpenRouterAdapter.token_estimate([large_message], %{model: "anthropic/claude-3.5-sonnet"})
          end,
          "Google Gemini (small)" => fn ->
            OpenRouterAdapter.token_estimate([small_message], %{model: "google/gemini-pro"})
          end,
          "Google Gemini (medium)" => fn ->
            OpenRouterAdapter.token_estimate([medium_message], %{model: "google/gemini-pro"})
          end,
          "Meta Llama (small)" => fn ->
            OpenRouterAdapter.token_estimate([small_message], %{model: "meta-llama/llama-3.1-70b-instruct"})
          end,
          "Meta Llama (medium)" => fn ->
            OpenRouterAdapter.token_estimate([medium_message], %{model: "meta-llama/llama-3.1-70b-instruct"})
          end
        },
        time: 5,
        memory_time: 2,
        pre_check: true,
        formatters: [
          {Console, extended_statistics: true},
          {HTML, file: "benchmarks/token_estimation.html"}
        ]
      ])

      # Multi-message benchmark
      IO.puts("\n📈 Multi-message Token Estimation\n")

      conversation_1 = [small_message]
      conversation_5 = List.duplicate(small_message, 5)
      conversation_10 = List.duplicate(small_message, 10)
      conversation_50 = List.duplicate(small_message, 50)

      apply(Benchee, :run, [
        %{
          "1 message" => fn ->
            OpenRouterAdapter.token_estimate(conversation_1, %{model: "openai/gpt-4o"})
          end,
          "5 messages" => fn ->
            OpenRouterAdapter.token_estimate(conversation_5, %{model: "openai/gpt-4o"})
          end,
          "10 messages" => fn ->
            OpenRouterAdapter.token_estimate(conversation_10, %{model: "openai/gpt-4o"})
          end,
          "50 messages" => fn ->
            OpenRouterAdapter.token_estimate(conversation_50, %{model: "openai/gpt-4o"})
          end
        },
        time: 3,
        memory_time: 2,
        formatters: [
          {Console, extended_statistics: true}
        ]
      ])
    end

    @doc """
    Benchmark message validation performance with varying message complexity.
    """
    def benchmark_message_validation do
      IO.puts("\n✅ Message Validation Performance Benchmarks\n")

      # Different message types and sizes
      simple_message = %{role: :user, content: "Hello"}
      medium_message = %{role: :assistant, content: generate_content(1000)}

      complex_message = %{
        role: :assistant,
        content: generate_content(5000),
        name: "TestBot",
        tool_calls: [%{id: "call_123", type: "function", function: %{name: "test"}}]
      }

      # Invalid messages for error path testing
      invalid_message_1 = %{content: "Missing role"}
      invalid_message_2 = %{role: :invalid_role, content: "Bad role"}
      invalid_message_3 = %{role: :user, content: nil}

      apply(Benchee, :run, [
        %{
          "Valid simple message" => fn ->
            Behaviour.validate_message(simple_message)
          end,
          "Valid medium message" => fn ->
            Behaviour.validate_message(medium_message)
          end,
          "Valid complex message" => fn ->
            Behaviour.validate_message(complex_message)
          end,
          "Invalid message (missing role)" => fn ->
            Behaviour.validate_message(invalid_message_1)
          end,
          "Invalid message (bad role)" => fn ->
            Behaviour.validate_message(invalid_message_2)
          end,
          "Invalid message (nil content)" => fn ->
            Behaviour.validate_message(invalid_message_3)
          end
        },
        time: 3,
        memory_time: 1,
        pre_check: true,
        formatters: [
          {Console, extended_statistics: true},
          {HTML, file: "benchmarks/message_validation.html"}
        ]
      ])

      # Batch validation benchmark
      IO.puts("\n📦 Batch Message Validation\n")

      batch_10 = List.duplicate(simple_message, 10)
      batch_100 = List.duplicate(simple_message, 100)
      batch_1000 = List.duplicate(simple_message, 1000)

      mixed_batch =
        [simple_message, medium_message, complex_message]
        |> List.duplicate(100)
        |> List.flatten()

      apply(Benchee, :run, [
        %{
          "10 simple messages" => fn ->
            validate_message_batch(batch_10)
          end,
          "100 simple messages" => fn ->
            validate_message_batch(batch_100)
          end,
          "1000 simple messages" => fn ->
            validate_message_batch(batch_1000)
          end,
          "300 mixed messages" => fn ->
            validate_message_batch(mixed_batch)
          end
        },
        time: 5,
        memory_time: 2,
        formatters: [
          {Console, extended_statistics: true}
        ]
      ])
    end

    @doc """
    Benchmark configuration loading and validation performance.
    """
    def benchmark_configuration do
      IO.puts("\n⚙️  Configuration Performance Benchmarks\n")

      # Setup different configuration scenarios
      setup_minimal_config()
      setup_full_config()

      apply(Benchee, :run, [
        %{
          "Provider info (cached)" => fn ->
            OpenRouterAdapter.provider_info()
          end,
          "Config validation (minimal)" => fn ->
            # This tests the private get_config function via a public method
            OpenRouterAdapter.token_estimate([%{role: :user, content: "test"}], %{model: "openai/gpt-4o"})
          end,
          "Model list generation" => fn ->
            info = OpenRouterAdapter.provider_info()
            info.model_categories
          end,
          "Model category filtering" => fn ->
            info = OpenRouterAdapter.provider_info()
            Enum.filter(info.models, &String.starts_with?(&1, "openai/"))
          end
        },
        time: 2,
        memory_time: 1,
        formatters: [
          {Console, extended_statistics: true},
          {HTML, file: "benchmarks/configuration.html"}
        ]
      ])
    end

    @doc """
    Benchmark memory usage patterns and garbage collection impact.
    """
    def benchmark_memory_usage do
      IO.puts("\n🧠 Memory Usage Benchmarks\n")

      # Force garbage collection before memory tests
      :erlang.garbage_collect()
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      receive do
      after
        100 -> :gc_complete
      end

      # Memory-intensive operations
      # 100KB content
      large_content = generate_content(100_000)
      # 1MB content
      huge_content = generate_content(1_000_000)

      large_message = %{role: :user, content: large_content}
      huge_message = %{role: :user, content: huge_content}

      # ~1MB total
      large_conversation = List.duplicate(large_message, 10)
      # ~10MB total
      huge_conversation = List.duplicate(large_message, 100)

      apply(Benchee, :run, [
        %{
          "Large message token estimation" => fn ->
            OpenRouterAdapter.token_estimate([large_message], %{model: "openai/gpt-4o"})
          end,
          "Huge message token estimation" => fn ->
            OpenRouterAdapter.token_estimate([huge_message], %{model: "openai/gpt-4o"})
          end,
          "Large conversation (10 msgs)" => fn ->
            OpenRouterAdapter.token_estimate(large_conversation, %{model: "openai/gpt-4o"})
          end,
          "Huge conversation (100 msgs)" => fn ->
            OpenRouterAdapter.token_estimate(huge_conversation, %{model: "openai/gpt-4o"})
          end
        },
        time: 3,
        # Extended memory measurement
        memory_time: 5,
        pre_check: true,
        formatters: [
          {Console, extended_statistics: true},
          {HTML, file: "benchmarks/memory_usage.html"}
        ],
        print: [
          fast_warning: false,
          configuration: false
        ]
      ])
    end

    @doc """
    Benchmark error handling performance overhead.
    """
    def benchmark_error_handling do
      IO.puts("\n❌ Error Handling Performance Benchmarks\n")

      # Valid operations (baseline)
      valid_message = %{role: :user, content: "Valid message"}
      valid_opts = %{model: "openai/gpt-4o", stream?: false}

      # Invalid operations (error paths)
      invalid_messages = [%{invalid: "message"}]
      # Missing model
      invalid_opts = %{stream?: false}

      # Configuration errors
      Application.delete_env(:prismatic_web, OpenRouterAdapter)

      apply(Benchee, :run, [
        %{
          # Success path (baseline)
          "Valid token estimation" => fn ->
            # Ensure config exists
            setup_test_environment()
            OpenRouterAdapter.token_estimate([valid_message], valid_opts)
          end,

          # Error paths
          "Invalid message validation" => fn ->
            setup_test_environment()
            OpenRouterAdapter.chat(invalid_messages, valid_opts)
          end,
          "Invalid options validation" => fn ->
            setup_test_environment()
            OpenRouterAdapter.chat([valid_message], invalid_opts)
          end,
          "Missing configuration error" => fn ->
            Application.delete_env(:prismatic_web, OpenRouterAdapter)
            OpenRouterAdapter.chat([valid_message], valid_opts)
          end,
          "Cancel request (not supported)" => fn ->
            OpenRouterAdapter.cancel_request("test-id")
          end
        },
        time: 3,
        memory_time: 1,
        formatters: [
          {Console, extended_statistics: true},
          {HTML, file: "benchmarks/error_handling.html"}
        ]
      ])

      # Restore configuration for subsequent tests
      setup_test_environment()
    end

    @doc """
    Benchmark concurrent performance characteristics.
    """
    def benchmark_concurrent_performance do
      IO.puts("\n🚀 Concurrent Performance Benchmarks\n")

      message = %{role: :user, content: generate_content(500)}
      opts = %{model: "openai/gpt-4o"}

      # Test different concurrency levels
      apply(Benchee, :run, [
        %{
          "Sequential (1x)" => fn ->
            OpenRouterAdapter.token_estimate([message], opts)
          end,
          "Concurrent (2x)" => fn ->
            tasks =
              for _ <- 1..2 do
                Task.async(fn -> OpenRouterAdapter.token_estimate([message], opts) end)
              end

            Enum.map(tasks, &Task.await/1)
          end,
          "Concurrent (4x)" => fn ->
            tasks =
              for _ <- 1..4 do
                Task.async(fn -> OpenRouterAdapter.token_estimate([message], opts) end)
              end

            Enum.map(tasks, &Task.await/1)
          end,
          "Concurrent (10x)" => fn ->
            tasks =
              for _ <- 1..10 do
                Task.async(fn -> OpenRouterAdapter.token_estimate([message], opts) end)
              end

            Enum.map(tasks, &Task.await/1)
          end,
          "Concurrent (50x)" => fn ->
            tasks =
              for _ <- 1..50 do
                Task.async(fn -> OpenRouterAdapter.token_estimate([message], opts) end)
              end

            Enum.map(tasks, &Task.await/1)
          end
        },
        time: 10,
        memory_time: 3,
        # Force sequential execution of benchmark functions
        parallel: 1,
        formatters: [
          {Console, extended_statistics: true},
          {HTML, file: "benchmarks/concurrent_performance.html"}
        ]
      ])
    end

    # Private helper functions

    defp setup_test_environment do
      Application.put_env(:prismatic_web, OpenRouterAdapter,
        # SEAL:HARDCODED_OK
        api_key: "test-api-key-for-benchmarks",
        base_url: "https://openrouter.ai/api/v1",
        timeout: 60_000,
        max_retries: 3,
        app_name: "BenchmarkApp",
        site_url: "https://benchmark.test"
      )
    end

    defp setup_minimal_config do
      Application.put_env(:prismatic_web, OpenRouterAdapter, api_key: "minimal-key")
    end

    defp setup_full_config do
      Application.put_env(:prismatic_web, OpenRouterAdapter,
        # SEAL:HARDCODED_OK
        api_key: "full-config-key",
        base_url: "https://openrouter.ai/api/v1",
        timeout: 30_000,
        max_retries: 5,
        app_name: "FullConfigApp",
        site_url: "https://fullconfig.test"
      )
    end

    defp generate_message(char_count) do
      %{
        role: :user,
        content: generate_content(char_count)
      }
    end

    defp generate_content(char_count) do
      # Generate realistic message content with varied vocabulary
      base_words = [
        "hello",
        "world",
        "artificial",
        "intelligence",
        "machine",
        "learning",
        "language",
        "model",
        "processing",
        "natural",
        "computer",
        "science",
        "algorithm",
        "data",
        "analysis",
        "performance",
        "optimization",
        "system",
        "application",
        "development",
        "engineering",
        "software",
        "architecture",
        "design",
        "implementation",
        "testing",
        "validation",
        "benchmark",
        "measurement",
        "evaluation",
        "comparison",
        "efficiency"
      ]

      content =
        base_words
        |> Stream.cycle()
        |> Stream.take_while(fn _ ->
          current_length =
            base_words
            |> Stream.cycle()
            |> Stream.take(Enum.random(1..length(base_words)))
            |> Enum.join(" ")
            |> String.length()

          current_length < char_count
        end)
        |> Enum.join(" ")

      # Pad or trim to exact character count
      cond do
        String.length(content) < char_count ->
          padding = String.duplicate("x", char_count - String.length(content))
          content <> " " <> padding

        String.length(content) > char_count ->
          String.slice(content, 0, char_count)

        true ->
          content
      end
    end

    defp validate_message_batch(messages) do
      Enum.reduce_while(messages, [], fn msg, acc ->
        case Behaviour.validate_message(msg) do
          {:ok, validated} -> {:cont, [validated | acc]}
          {:error, _reason} -> {:halt, {:error, :validation_failed}}
        end
      end)
    end
  end
end
