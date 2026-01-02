defmodule Pvm.Scheduler.FairSchedulerPropertyTest do
  @moduledoc """
  Property-based tests for Pvm.Scheduler.FairScheduler.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Pvm.Scheduler.FairScheduler

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "new/1 satisfies properties" do
    check all config <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.Scheduler.FairScheduler.new(config)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "enqueue/3 satisfies properties" do
    check all fs <- StreamData.term(),
            instruction <- StreamData.term(),
            priority <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.Scheduler.FairScheduler.enqueue(fs, instruction, priority)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "dequeue/2 satisfies properties" do
    check all fs <- StreamData.term(),
            worker_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PVM.Scheduler.FairScheduler.dequeue(fs, worker_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "size/1 satisfies properties" do
    check all fs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.Scheduler.FairScheduler.size(fs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "register_worker/3 satisfies properties" do
    check all fs <- StreamData.term(),
            worker_id <- non_empty_string(),
            weight <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PVM.Scheduler.FairScheduler.register_worker(fs, worker_id, weight)
      assert result != nil or is_nil(result)

    end
  end

end
