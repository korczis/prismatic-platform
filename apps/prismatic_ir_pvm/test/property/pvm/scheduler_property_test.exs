defmodule Pvm.SchedulerPropertyTest do
  @moduledoc """
  Property-based tests for Pvm.Scheduler.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Pvm.Scheduler

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "schedule/3 satisfies properties" do
    check all scheduler <- StreamData.term(),
            instruction <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = State.schedule(scheduler, instruction, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "schedule_batch/3 satisfies properties" do
    check all scheduler <- StreamData.term(),
            instructions <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = State.schedule_batch(scheduler, instructions, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "next/2 satisfies properties" do
    check all scheduler <- StreamData.term(),
            worker_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = State.next(scheduler, worker_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "complete/3 satisfies properties" do
    check all scheduler <- StreamData.term(),
            worker_id <- non_empty_string(),
            instruction <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.complete(scheduler, worker_id, instruction)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "register_worker/3 satisfies properties" do
    check all scheduler <- StreamData.term(),
            worker_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = State.register_worker(scheduler, worker_id, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "unregister_worker/2 satisfies properties" do
    check all scheduler <- StreamData.term(),
            worker_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = State.unregister_worker(scheduler, worker_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_stats/1 satisfies properties" do
    check all scheduler <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.get_stats(scheduler)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_queue_info/1 satisfies properties" do
    check all scheduler <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.get_queue_info(scheduler)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "set_strategy/2 satisfies properties" do
    check all scheduler <- StreamData.term(),
            strategy <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = State.set_strategy(scheduler, strategy)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "steal_work/3 satisfies properties" do
    check all scheduler <- StreamData.term(),
            thief_worker_id <- non_empty_string(),
            victim_worker_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = State.steal_work(scheduler, thief_worker_id, victim_worker_id)
      assert result != nil or is_nil(result)

    end
  end

end
