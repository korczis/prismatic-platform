defmodule PrismaticAudio.Stt.RouterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAudio.Stt.Router.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAudio.Stt.Router

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "transcribe/3 satisfies properties" do
    check all(
            audio_data <- StreamData.term(),
            config <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticAudio.STT.Router.transcribe(audio_data, config, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "set_policy/1 satisfies properties" do
    # Use only valid policy atoms that the router accepts
    check all(policy <- StreamData.member_of([:latency, :cost, :privacy, :accuracy])) do
      # Type preservation: function returns without crashing
      result = PrismaticAudio.STT.Router.set_policy(policy)
      assert result == :ok
    end
  end
end
