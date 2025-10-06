defmodule PrismaticWeb.Prompts.Adapters.ProviderAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Prompts.Adapters.ProviderAdapter
  alias PrismaticWeb.Prompts.Executor

  describe "execute/2 sync mode" do
    test "executes prompt with OpenAI provider" do
      opts = %{
        mode: :sync,
        provider: :openai,
        model: "gpt-4",
        temperature: 0.7,
        timeout: 30_000,
        run_id: Executor.generate_run_id()
      }

      assert {:ok, result} = ProviderAdapter.execute("Test prompt", opts)
      assert is_binary(result.output)
      assert result.run_id == opts.run_id
      assert is_map(result.usage)
      assert result.usage.tokens > 0
      assert result.usage.latency_ms > 0
    end

    test "executes prompt with Anthropic provider" do
      opts = %{
        mode: :sync,
        provider: :anthropic,
        model: "claude-3-haiku",
        timeout: 30_000,
        run_id: Executor.generate_run_id()
      }

      assert {:ok, result} = ProviderAdapter.execute("Test prompt", opts)
      assert is_binary(result.output)
      assert result.run_id == opts.run_id
      assert is_map(result.usage)
    end
  end

  describe "execute/2 stream mode" do
    test "starts streaming execution" do
      opts = %{
        mode: :stream,
        provider: :openai,
        model: "gpt-4",
        timeout: 60_000,
        run_id: Executor.generate_run_id()
      }

      assert {:ok, result} = ProviderAdapter.execute("Test prompt", opts)
      assert is_reference(result.stream_ref)
      assert result.run_id == opts.run_id
    end
  end

  describe "validate_options/1" do
    test "validates valid provider options" do
      opts = %{
        mode: :sync,
        provider: :openai,
        model: "gpt-4",
        temperature: 0.7,
        max_tokens: 1000,
        timeout: 30_000,
        run_id: "test_run"
      }

      assert ProviderAdapter.validate_options(opts) == :ok
    end
    end

    test "rejects unsupported provider" do
      opts = %{
        mode: :sync,
        provider: :unsupported,
        timeout: 30_000,
        run_id: "test_run"
      }

      assert {:error, message} = ProviderAdapter.validate_options(opts)
      assert message =~ "Unsupported provider"
    end

    test "rejects invalid temperature" do
      opts = %{
        mode: :sync,
        provider: :openai,
        temperature: 3.0,  # Too high
        timeout: 30_000,
        run_id: "test_run"
      }

      assert {:error, message} = ProviderAdapter.validate_options(opts)
      assert message =~ "Temperature must be between 0.0 and 2.0"
    end
  end

  describe "get_info/0" do
    test "returns adapter information" do
      info = ProviderAdapter.get_info()

      assert info.name == "LLM Provider Adapter"
      assert info.type == :provider
      assert info.status == :available
      assert :sync_execution in info.capabilities
      assert :stream_execution in info.capabilities
      assert is_map(info.config)
      assert is_map(info.health)
    end
  end
end
