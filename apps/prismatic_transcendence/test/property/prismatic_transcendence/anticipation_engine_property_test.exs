defmodule PrismaticTranscendence.AnticipationEnginePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTranscendence.AnticipationEngine.

  Uses StreamData for property-based testing with properly structured
  prediction maps matching the GenServer's expected input format.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticTranscendence.AnticipationEngine

  # Generator for valid prediction maps matching execute_intervention/1 expectations
  defp prediction_generator do
    StreamData.fixed_map(%{
      issue_type:
        StreamData.member_of([
          :quality_degradation,
          :test_regression,
          :architecture_drift,
          :performance_issue
        ]),
      confidence: StreamData.float(min: 0.0, max: 1.0),
      estimated_time_to_occurrence_minutes: StreamData.integer(1..120),
      prevention_strategy:
        StreamData.member_of([
          :enhanced_quality_gates,
          :adaptive_test_generation,
          :proactive_refactoring,
          :early_warning,
          :auto_evolution
        ]),
      severity: StreamData.member_of([:low, :medium, :high, :critical]),
      affected_modules:
        StreamData.list_of(StreamData.string(:alphanumeric, min_length: 1), max_length: 3)
    })
  end

  @tag :property
  property "execute_intervention/1 satisfies properties" do
    check all(prediction <- prediction_generator()) do
      result = AnticipationEngine.execute_intervention(prediction)

      # Should return {:ok, _} or {:error, _} tuple
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
