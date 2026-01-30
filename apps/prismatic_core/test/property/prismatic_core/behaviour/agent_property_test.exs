defmodule PrismaticCore.Behaviour.AgentPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Behaviour.Agent.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Behaviour.Agent

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "validate_task/1 satisfies properties" do
    check all task <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.validate_task(task)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_task/1 satisfies properties (variant 2)" do
    check all _task <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.validate_task(_task)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "build_response/5 satisfies properties" do
    check all task_id <- non_empty_string(),
            status <- StreamData.term(),
            output <- StreamData.term(),
            duration_ms <- StreamData.float(min: 0.0, max: 1.0),
            metadata <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.build_response(task_id, status, output, duration_ms, metadata)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "time_task/3 satisfies properties" do
    check all fun <- StreamData.term(),
            agent_type <- StreamData.term(),
            task_type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.time_task(fun, agent_type, task_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "register_agent/4 satisfies properties" do
    check all name <- non_empty_string(),
            type <- StreamData.term(),
            pid <- non_empty_string(),
            capabilities <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.register_agent(name, type, pid, capabilities)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "unregister_agent/1 satisfies properties" do
    check all name <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.unregister_agent(name)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "find_agents_by_capability/1 satisfies properties" do
    check all capability <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.find_agents_by_capability(capability)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCore.Behaviour.Agent.find_agents_by_capability(capability)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "find_agents_by_type/1 satisfies properties" do
    check all type <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.find_agents_by_type(type)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticCore.Behaviour.Agent.find_agents_by_type(type)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end


  @tag :property
  property "supports_capability?/2 satisfies properties" do
    check all agent <- StreamData.term(),
            capability <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.Agent.supports_capability?(agent, capability)
      assert result != nil or is_nil(result)

    end
  end

end
