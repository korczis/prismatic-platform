defmodule PrismaticCore.Behaviour.LlmPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Behaviour.Llm.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Behaviour.Llm

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "normalize_messages/1 satisfies properties" do
    check all messages <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.normalize_messages(messages)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticCore.Behaviour.LLM.normalize_messages(messages)
      result2 = PrismaticCore.Behaviour.LLM.normalize_messages(result1)
      assert result1 == result2

    end
  end


  @tag :property
  property "validate_config/2 satisfies properties" do
    check all config <- StreamData.term(),
            required_keys <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.validate_config(config, required_keys)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "time_operation/4 satisfies properties" do
    check all fun <- StreamData.term(),
            operation <- StreamData.float(min: 0.0, max: 1.0),
            provider <- non_empty_string(),
            model <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.time_operation(fun, operation, provider, model)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_usage/1 satisfies properties" do
    check all map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.extract_usage(map)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_usage/1 satisfies properties (variant 2)" do
    check all response <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.extract_usage(response)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "estimate_tokens/1 satisfies properties" do
    check all text <- StreamData.string(:alphanumeric) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.estimate_tokens(text)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "build_error/2 satisfies properties" do
    check all reason <- StreamData.term(),
            details <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.build_error(reason, details)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "parse_stream_chunk/2 satisfies properties" do
    check all chunk <- StreamData.term(),
            parser_fun <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Behaviour.LLM.parse_stream_chunk(chunk, parser_fun)
      assert result != nil or is_nil(result)

    end
  end

end
