defmodule PrismaticWeb.Integration.AiSalesAccelerationTest do
  @moduledoc """
  Integration test for AI Sales Acceleration Engine

  Simple integration test to verify the AI Sales Acceleration Engine
  integrates correctly with existing customer acquisition infrastructure.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.AiSalesAcceleration.Engine

  @moduletag :integration

  test "AI Sales Acceleration Engine integrates with existing systems" do
    # Test basic functionality
    assert {:ok, analytics} = Engine.get_sales_performance_analytics()
    assert is_map(analytics)
    assert Map.has_key?(analytics, :performance_metrics)
    assert Map.has_key?(analytics, :ai_insights)

    # Test lead generation
    target_profile = %{industry: "technology", company_size: "enterprise"}
    generation_params = %{target_quantity: 5, timeline_days: 30}

    assert {:ok, results} = Engine.execute_autonomous_lead_generation(target_profile, generation_params)
    assert is_list(results.prospects)
    assert is_float(results.confidence_score)

    # Test sequence optimization
    sequence_config = %{type: :email, current_performance: %{}}
    performance_data = %{samples: 100}

    assert {:ok, optimization} = Engine.optimize_sales_sequences(sequence_config, performance_data)
    assert is_map(optimization.optimized_sequence)
    assert is_number(optimization.projected_improvement)

    # Test deal acceleration
    deal_id = Ecto.UUID.generate()
    assert {:ok, acceleration} = Engine.accelerate_deal_progression(deal_id, :standard)
    assert is_map(acceleration.acceleration_plan)
    assert is_number(acceleration.timeline_reduction)

    # Test Fortune 500 pipeline generation
    fortune_config = %{target_industries: ["technology"], revenue_threshold: 1_000_000_000}
    pipeline_targets = %{target_companies: 10, target_pipeline_value: 50_000_000}

    assert {:ok, pipeline} = Engine.generate_fortune_500_pipeline(fortune_config, pipeline_targets)
    assert is_map(pipeline.fortune_500_pipeline)
    assert is_list(pipeline.executive_contacts)
  end

  test "Engine handles invalid inputs gracefully" do
    # Test with empty/nil inputs
    assert {:ok, _} = Engine.get_sales_performance_analytics()

    # Lead generation with minimal data
    result = Engine.execute_autonomous_lead_generation(%{}, %{target_quantity: 1})
    assert match?({:ok, _}, result) or match?({:error, _}, result)

    # Sequence optimization with empty data
    result = Engine.optimize_sales_sequences(%{}, %{})
    assert match?({:ok, _}, result) or match?({:error, _}, result)
  end

  test "Engine functions complete within reasonable time" do
    start_time = System.monotonic_time()

    # Test multiple functions
    {:ok, _} = Engine.get_sales_performance_analytics()
    {:ok, _} = Engine.execute_autonomous_lead_generation(%{industry: "tech"}, %{target_quantity: 5})

    end_time = System.monotonic_time()
    duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

    # Should complete within 3 seconds
    assert duration_ms < 3000, "AI Sales functions took #{duration_ms}ms, expected < 3000ms"
  end
end
