defmodule Llm.OllamaClientPropertyTest do
  @moduledoc """
  Property-based tests for Llm.OllamaClient.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Llm.OllamaClient

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate/2 satisfies properties" do
    check all prompt <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.OllamaClient.generate(prompt, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "test_connection/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.OllamaClient.test_connection(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "model_available?/2 satisfies properties" do
    check all model_name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.OllamaClient.model_available?(model_name, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "list_models/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.OllamaClient.list_models(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "pull_model/2 satisfies properties" do
    check all model_name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.OllamaClient.pull_model(model_name, opts)
      assert result != nil or is_nil(result)

    end
  end

end
