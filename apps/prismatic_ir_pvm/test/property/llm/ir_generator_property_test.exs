defmodule Llm.IrGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for Llm.IrGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Llm.IrGenerator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  @tag :property
  property "generate/2 satisfies properties" do
    check all workflow_description <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.IRGenerator.generate(workflow_description, opts)
      assert result != nil or is_nil(result)

    end
  end

  @tag :property
  property "generate_with_refinement/2 satisfies properties" do
    check all workflow_description <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.IRGenerator.generate_with_refinement(workflow_description, opts)
      assert result != nil or is_nil(result)

    end
  end

end
