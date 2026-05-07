defmodule Prismatic.LLM.CostTrackerTest do
  @moduledoc """
  Comprehensive tests for Prismatic.LLM.CostTracker.

  Tests cover:
  - Basic usage tracking
  - Multi-tenant isolation
  - Provider/model granularity
  - Time-windowed aggregation
  - Quota enforcement
  - Cost calculation accuracy
  - Export functionality
  """

  use ExUnit.Case, async: true

  alias Prismatic.LLM.CostTracker

  @test_tenant "test_tenant_#{:erlang.unique_integer([:positive])}"
  @test_provider :openai
  @test_model "gpt-4"

  setup do
    # Start CostTracker with test configuration
    test_table = :"cost_tracker_test_#{:erlang.unique_integer([:positive])}"

    {:ok, pid} =
      CostTracker.start_link(
        name: :"cost_tracker_#{:erlang.unique_integer([:positive])}",
        ets_table: test_table,
        persistence_enabled: false,
        default_quotas: %{
          daily_requests: 100,
          daily_tokens: 10_000,
          daily_cost: 10.0,
          monthly_requests: 1000,
          monthly_tokens: 100_000,
          monthly_cost: 100.0
        }
      )

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, pid: pid, table: test_table}
  end

  describe "calculate_cost/4" do
    test "calculates OpenAI GPT-4 costs correctly" do
      # GPT-4: $30/1M input, $60/1M output
      cost = CostTracker.calculate_cost(:openai, "gpt-4", 1000, 500)
      expected = 1000 / 1_000_000 * 30.0 + 500 / 1_000_000 * 60.0
      assert_in_delta cost, expected, 0.000001
    end

    test "calculates OpenAI GPT-4-turbo costs correctly" do
      # GPT-4-turbo: $10/1M input, $30/1M output
      cost = CostTracker.calculate_cost(:openai, "gpt-4-turbo", 1000, 500)
      expected = 1000 / 1_000_000 * 10.0 + 500 / 1_000_000 * 30.0
      assert_in_delta cost, expected, 0.000001
    end

    test "calculates Anthropic Claude costs correctly" do
      # Claude 3.5 Sonnet: $3/1M input, $15/1M output
      cost = CostTracker.calculate_cost(:anthropic, "claude-3.5-sonnet", 1000, 500)
      expected = 1000 / 1_000_000 * 3.0 + 500 / 1_000_000 * 15.0
      assert_in_delta cost, expected, 0.000001
    end

    test "returns zero cost for local providers" do
      assert CostTracker.calculate_cost(:ollama, "llama2", 1000, 500) == 0.0
      assert CostTracker.calculate_cost(:lm_studio, "any-model", 1000, 500) == 0.0
    end

    test "uses default pricing for unknown models" do
      cost = CostTracker.calculate_cost(:openai, "unknown-model", 1000, 500)
      # Default OpenAI: $5/1M input, $15/1M output
      expected = 1000 / 1_000_000 * 5.0 + 500 / 1_000_000 * 15.0
      assert_in_delta cost, expected, 0.000001
    end
  end

  describe "get_pricing/2" do
    test "returns correct pricing for known models" do
      pricing = CostTracker.get_pricing(:openai, "gpt-4")
      assert pricing.input == 30.0
      assert pricing.output == 60.0
    end

    test "returns default pricing for unknown models" do
      pricing = CostTracker.get_pricing(:openai, "unknown")
      assert pricing.input == 5.0
      assert pricing.output == 15.0
    end

    test "returns zero pricing for local providers" do
      pricing = CostTracker.get_pricing(:ollama, nil)
      assert pricing.input == 0.0
      assert pricing.output == 0.0
    end
  end

  describe "increment/4" do
    test "increments usage for a tenant", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      :ok =
        GenServer.cast(
          pid,
          {:increment, tenant, :openai, "gpt-4",
           %{
             prompt_tokens: 100,
             completion_tokens: 200
           }}
        )

      # Allow cast to process
      Process.sleep(50)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :all_time}, 5_000)

      assert usage.request_count == 1
      assert usage.prompt_tokens == 100
      assert usage.completion_tokens == 200
      assert usage.total_tokens == 300
      assert usage.total_cost > 0
    end

    test "accumulates multiple increments", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      for _ <- 1..5 do
        GenServer.cast(
          pid,
          {:increment, tenant, :openai, "gpt-4",
           %{
             prompt_tokens: 100,
             completion_tokens: 100
           }}
        )
      end

      Process.sleep(100)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :all_time}, 5_000)

      assert usage.request_count == 5
      assert usage.prompt_tokens == 500
      assert usage.completion_tokens == 500
      assert usage.total_tokens == 1000
    end

    test "tracks usage by provider and model separately", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      GenServer.cast(
        pid,
        {:increment, tenant, :anthropic, "claude-3.5-sonnet",
         %{
           prompt_tokens: 200,
           completion_tokens: 200
         }}
      )

      Process.sleep(100)

      {:ok, breakdown} = GenServer.call(pid, {:get_usage_breakdown, tenant}, 5_000)

      assert Map.has_key?(breakdown, :openai)
      assert Map.has_key?(breakdown, :anthropic)
      assert Map.has_key?(breakdown.openai, "gpt-4")
      assert Map.has_key?(breakdown.anthropic, "claude-3.5-sonnet")
    end
  end

  describe "get_usage/2" do
    test "returns error for unknown tenant", %{pid: pid} do
      result = GenServer.call(pid, {:get_usage, "unknown_tenant", :all_time}, 5_000)
      assert result == {:error, :tenant_not_found}
    end

    test "returns all_time usage by default", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      Process.sleep(50)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :all_time}, 5_000)

      assert usage.request_count == 1
      assert usage.total_tokens == 200
    end

    test "returns daily usage", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      Process.sleep(50)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :daily}, 5_000)

      assert usage.request_count == 1
    end

    test "returns monthly usage", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      Process.sleep(50)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :monthly}, 5_000)

      assert usage.request_count == 1
    end
  end

  describe "check_quota/1" do
    test "returns ok with remaining quota when under limits", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      Process.sleep(50)

      {:ok, remaining} = GenServer.call(pid, {:check_quota, tenant}, 5_000)

      assert remaining.daily.requests == 99
      assert remaining.daily.tokens == 9800
      assert remaining.monthly.requests == 999
    end

    test "returns error when quota exceeded", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      # Exceed daily request quota (100)
      for _ <- 1..101 do
        GenServer.cast(
          pid,
          {:increment, tenant, :openai, "gpt-4",
           %{
             prompt_tokens: 10,
             completion_tokens: 10
           }}
        )
      end

      Process.sleep(200)

      result = GenServer.call(pid, {:check_quota, tenant}, 5_000)
      assert result == {:error, :quota_exceeded}
    end

    test "returns approaching_limit when at warning threshold", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      # Use 80% of daily requests (80 out of 100)
      for _ <- 1..81 do
        GenServer.cast(
          pid,
          {:increment, tenant, :openai, "gpt-4",
           %{
             prompt_tokens: 10,
             completion_tokens: 10
           }}
        )
      end

      Process.sleep(200)

      result = GenServer.call(pid, {:check_quota, tenant}, 5_000)
      assert result == {:error, :approaching_limit}
    end
  end

  describe "set_tenant_quota/2" do
    test "allows custom quotas per tenant", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      # Set higher quotas
      :ok =
        GenServer.call(
          pid,
          {:set_tenant_quota, tenant,
           %{
             daily_requests: 1000,
             daily_tokens: 100_000,
             daily_cost: 100.0
           }},
          5_000
        )

      # Use more than default daily limit
      for _ <- 1..150 do
        GenServer.cast(
          pid,
          {:increment, tenant, :openai, "gpt-4",
           %{
             prompt_tokens: 10,
             completion_tokens: 10
           }}
        )
      end

      Process.sleep(300)

      # Should still be within custom quota
      {:ok, _remaining} = GenServer.call(pid, {:check_quota, tenant}, 5_000)
    end
  end

  describe "reset_usage/2" do
    test "resets daily usage", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      Process.sleep(50)

      :ok = GenServer.call(pid, {:reset_usage, tenant, :daily}, 5_000)

      result = GenServer.call(pid, {:get_usage, tenant, :daily}, 5_000)
      assert result == {:error, :tenant_not_found}
    end

    test "preserves all_time usage when resetting daily", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      Process.sleep(50)

      :ok = GenServer.call(pid, {:reset_usage, tenant, :daily}, 5_000)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :all_time}, 5_000)
      assert usage.request_count == 1
    end
  end

  describe "export_billing_data/0" do
    test "exports all tenant data", %{pid: pid} do
      tenant1 = "tenant_1_#{:erlang.unique_integer([:positive])}"
      tenant2 = "tenant_2_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant1, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      GenServer.cast(
        pid,
        {:increment, tenant2, :anthropic, "claude-3.5-sonnet",
         %{
           prompt_tokens: 200,
           completion_tokens: 200
         }}
      )

      Process.sleep(100)

      data = GenServer.call(pid, :export_billing_data, 5_000)

      assert length(data) == 2

      tenant_ids = Enum.map(data, & &1.tenant_id)
      assert tenant1 in tenant_ids
      assert tenant2 in tenant_ids

      tenant1_data = Enum.find(data, &(&1.tenant_id == tenant1))
      assert tenant1_data.all_time.request_count == 1
      assert tenant1_data.all_time.total_tokens == 200
      assert Map.has_key?(tenant1_data.by_provider, :openai)
    end
  end

  describe "multi-tenant isolation" do
    test "tenants cannot see each other's usage", %{pid: pid} do
      tenant1 = "tenant_a_#{:erlang.unique_integer([:positive])}"
      tenant2 = "tenant_b_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant1, :openai, "gpt-4",
         %{
           prompt_tokens: 1000,
           completion_tokens: 1000
         }}
      )

      GenServer.cast(
        pid,
        {:increment, tenant2, :anthropic, "claude-3.5-sonnet",
         %{
           prompt_tokens: 500,
           completion_tokens: 500
         }}
      )

      Process.sleep(100)

      {:ok, tenant1_usage} = GenServer.call(pid, {:get_usage, tenant1, :all_time}, 5_000)
      {:ok, tenant2_usage} = GenServer.call(pid, {:get_usage, tenant2, :all_time}, 5_000)

      assert tenant1_usage.total_tokens == 2000
      assert tenant2_usage.total_tokens == 1000

      {:ok, tenant1_breakdown} = GenServer.call(pid, {:get_usage_breakdown, tenant1}, 5_000)
      {:ok, tenant2_breakdown} = GenServer.call(pid, {:get_usage_breakdown, tenant2}, 5_000)

      assert Map.has_key?(tenant1_breakdown, :openai)
      refute Map.has_key?(tenant1_breakdown, :anthropic)

      assert Map.has_key?(tenant2_breakdown, :anthropic)
      refute Map.has_key?(tenant2_breakdown, :openai)
    end
  end

  describe "cost calculation accuracy" do
    test "accumulated costs match sum of individual calculations", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      # Track expected cost manually
      expected_cost = 0.0

      requests = [
        {:openai, "gpt-4", 100, 200},
        {:openai, "gpt-4-turbo", 150, 250},
        {:anthropic, "claude-3.5-sonnet", 200, 300}
      ]

      expected_cost =
        Enum.reduce(requests, expected_cost, fn {provider, model, prompt, completion}, acc ->
          GenServer.cast(
            pid,
            {:increment, tenant, provider, model,
             %{
               prompt_tokens: prompt,
               completion_tokens: completion
             }}
          )

          acc + CostTracker.calculate_cost(provider, model, prompt, completion)
        end)

      Process.sleep(150)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :all_time}, 5_000)

      assert_in_delta usage.total_cost, expected_cost, 0.000001
    end
  end

  describe "usage data structure" do
    test "usage contains all required fields", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 200
         }}
      )

      Process.sleep(50)

      {:ok, usage} = GenServer.call(pid, {:get_usage, tenant, :all_time}, 5_000)

      assert Map.has_key?(usage, :request_count)
      assert Map.has_key?(usage, :prompt_tokens)
      assert Map.has_key?(usage, :completion_tokens)
      assert Map.has_key?(usage, :total_tokens)
      assert Map.has_key?(usage, :total_cost)
      assert Map.has_key?(usage, :last_updated)
    end

    test "breakdown contains provider and model hierarchy", %{pid: pid} do
      tenant = "tenant_#{:erlang.unique_integer([:positive])}"

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-4",
         %{
           prompt_tokens: 100,
           completion_tokens: 100
         }}
      )

      GenServer.cast(
        pid,
        {:increment, tenant, :openai, "gpt-3.5-turbo",
         %{
           prompt_tokens: 50,
           completion_tokens: 50
         }}
      )

      Process.sleep(100)

      {:ok, breakdown} = GenServer.call(pid, {:get_usage_breakdown, tenant}, 5_000)

      assert Map.has_key?(breakdown, :openai)
      assert Map.has_key?(breakdown.openai, "gpt-4")
      assert Map.has_key?(breakdown.openai, "gpt-3.5-turbo")

      assert breakdown.openai["gpt-4"].total_tokens == 200
      assert breakdown.openai["gpt-3.5-turbo"].total_tokens == 100
    end
  end
end
