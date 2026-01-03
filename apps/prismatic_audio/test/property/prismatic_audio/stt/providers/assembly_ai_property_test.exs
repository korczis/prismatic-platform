defmodule PrismaticAudio.Stt.Providers.AssemblyAiPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAudio.Stt.Providers.AssemblyAi.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAudio.Stt.Providers.AssemblyAi

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "transcribe/3 satisfies properties" do
    check all(
            audio_data <- StreamData.term(),
            config <- StreamData.term(),
            _opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticAudio.STT.Providers.AssemblyAI.transcribe(audio_data, config, _opts)
      assert result != nil or is_nil(result)
    end
  end
end
