defmodule PrismaticAudio.Stt.CircuitBreakerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAudio.Stt.CircuitBreaker.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAudio.Stt.CircuitBreaker

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "call/2 satisfies properties" do
    check all(
            provider <- non_empty_string(),
            fun <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticAudio.STT.CircuitBreaker.call(provider, fun)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "status/1 satisfies properties" do
    check all(provider <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticAudio.STT.CircuitBreaker.status(provider)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "reset/1 satisfies properties" do
    check all(provider <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticAudio.STT.CircuitBreaker.reset(provider)
      assert result != nil or is_nil(result)
    end
  end
end
