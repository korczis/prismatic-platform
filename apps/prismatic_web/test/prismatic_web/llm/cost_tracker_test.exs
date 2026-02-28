defmodule PrismaticWeb.LLM.CostTrackerTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.CostTracker

  describe "track_usage/2" do
    test "tracks usage and returns cost breakdown" do
      turn_id = "turn-#{System.unique_integer([:positive])}"

      usage = %{
        input_tokens: 100,
        output_tokens: 50,
        total_tokens: 150,
        model: "gpt-4"
      }

      assert {:ok, cost} = CostTracker.track_usage(turn_id, usage)

      assert is_map(cost)
      assert Map.has_key?(cost, :input_cost)
      assert Map.has_key?(cost, :output_cost)
      assert Map.has_key?(cost, :total_cost)
      assert Map.has_key?(cost, :currency)
    end

    test "returns USD currency" do
      turn_id = "turn-usd-test"
      usage = %{input_tokens: 10, output_tokens: 5, total_tokens: 15}

      assert {:ok, cost} = CostTracker.track_usage(turn_id, usage)
      assert cost.currency == "USD"
    end

    test "returns zero costs for stub implementation" do
      turn_id = "turn-zero-test"
      usage = %{input_tokens: 100, output_tokens: 50}

      assert {:ok, cost} = CostTracker.track_usage(turn_id, usage)
      assert cost.input_cost == 0.0
      assert cost.output_cost == 0.0
      assert cost.total_cost == 0.0
    end

    test "accepts various usage formats" do
      turn_id = "turn-various-test"

      # Minimal usage
      assert {:ok, _cost} = CostTracker.track_usage(turn_id, %{})

      # With model
      assert {:ok, _cost} = CostTracker.track_usage(turn_id, %{model: "gpt-3.5-turbo"})

      # Full usage
      assert {:ok, _cost} =
               CostTracker.track_usage(turn_id, %{
                 input_tokens: 200,
                 output_tokens: 100,
                 model: "gpt-4",
                 provider: "openai"
               })
    end

    test "handles different turn IDs" do
      usage = %{input_tokens: 50}

      assert {:ok, _cost} = CostTracker.track_usage("turn-1", usage)
      assert {:ok, _cost} = CostTracker.track_usage("turn-2", usage)
      assert {:ok, _cost} = CostTracker.track_usage("turn-abc-xyz", usage)
    end
  end

  describe "get_summary/0" do
    test "returns cost summary metrics" do
      summary = CostTracker.get_summary()

      assert is_map(summary)
      assert Map.has_key?(summary, :total_cost_today)
      assert Map.has_key?(summary, :total_cost_month)
      assert Map.has_key?(summary, :avg_cost_per_request)
      assert Map.has_key?(summary, :requests_today)
      assert Map.has_key?(summary, :currency)
    end

    test "returns zero values for stub implementation" do
      summary = CostTracker.get_summary()

      assert summary.total_cost_today == 0.0
      assert summary.total_cost_month == 0.0
      assert summary.avg_cost_per_request == 0.0
      assert summary.requests_today == 0
    end

    test "returns USD currency" do
      summary = CostTracker.get_summary()
      assert summary.currency == "USD"
    end

    test "all summary values are numeric or strings" do
      summary = CostTracker.get_summary()

      assert is_float(summary.total_cost_today) or is_integer(summary.total_cost_today)
      assert is_float(summary.total_cost_month) or is_integer(summary.total_cost_month)
      assert is_float(summary.avg_cost_per_request) or is_integer(summary.avg_cost_per_request)
      assert is_integer(summary.requests_today)
      assert is_binary(summary.currency)
    end

    test "can be called multiple times consistently" do
      summary1 = CostTracker.get_summary()
      summary2 = CostTracker.get_summary()

      # For stub implementation, should return same values
      assert summary1 == summary2
    end
  end

  describe "integration scenarios" do
    test "can track multiple requests in sequence" do
      for i <- 1..10 do
        turn_id = "turn-seq-#{i}"
        usage = %{input_tokens: i * 10, output_tokens: i * 5}

        assert {:ok, _cost} = CostTracker.track_usage(turn_id, usage)
      end

      # Summary should still work
      summary = CostTracker.get_summary()
      assert is_map(summary)
    end

    test "handles concurrent tracking" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            turn_id = "turn-concurrent-#{i}"
            usage = %{input_tokens: 100, output_tokens: 50}
            CostTracker.track_usage(turn_id, usage)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed
      Enum.each(results, fn result ->
        assert {:ok, _cost} = result
      end)
    end

    test "tracks usage and gets summary in sequence" do
      # Track some usage
      assert {:ok, _cost} =
               CostTracker.track_usage("turn-integrated", %{
                 input_tokens: 1000,
                 output_tokens: 500
               })

      # Get summary (should still work for stub)
      summary = CostTracker.get_summary()
      assert summary.currency == "USD"
    end
  end

  describe "edge cases" do
    test "handles empty usage map" do
      assert {:ok, cost} = CostTracker.track_usage("turn-empty", %{})
      assert cost.total_cost == 0.0
    end

    test "handles nil-like values gracefully" do
      # Should not crash even with unusual input
      assert {:ok, _cost} = CostTracker.track_usage("turn-nil-test", %{tokens: nil})
    end

    test "handles very large token counts" do
      usage = %{
        input_tokens: 1_000_000,
        output_tokens: 500_000
      }

      assert {:ok, cost} = CostTracker.track_usage("turn-large", usage)
      assert is_map(cost)
    end

    test "handles zero token counts" do
      usage = %{
        input_tokens: 0,
        output_tokens: 0,
        total_tokens: 0
      }

      assert {:ok, cost} = CostTracker.track_usage("turn-zero-tokens", usage)
      assert cost.total_cost == 0.0
    end
  end
end
