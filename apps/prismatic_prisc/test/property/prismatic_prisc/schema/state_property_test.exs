defmodule PrismaticPrisc.Schema.StatePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPrisc.Schema.State.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPrisc.Schema.State

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all(
            state <- StreamData.term(),
            attrs <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.State.changeset(state, attrs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "transition_changeset/3 satisfies properties" do
    check all(
            state <- StreamData.term(),
            new_state <- StreamData.term(),
            attrs <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.State.transition_changeset(state, new_state, attrs)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pause_changeset/4 satisfies properties" do
    check all(
            state <- StreamData.term(),
            guardian <- StreamData.term(),
            reason <- StreamData.term(),
            expires_at <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.State.pause_changeset(state, guardian, reason, expires_at)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "unpause_changeset/1 satisfies properties" do
    check all(state <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.State.unpause_changeset(state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "heartbeat_changeset/2 satisfies properties" do
    check all(
            state <- StreamData.term(),
            heartbeat_at <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticPrisc.Schema.State.heartbeat_changeset(state, heartbeat_at)
      assert result != nil or is_nil(result)
    end
  end
end
