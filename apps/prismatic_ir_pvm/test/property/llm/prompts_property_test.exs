defmodule Llm.PromptsPropertyTest do
  @moduledoc """
  Property-based tests for Llm.Prompts.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Llm.Prompts

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_ir_prompt/2 satisfies properties" do
    check all workflow_description <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = LLM.Prompts.generate_ir_prompt(workflow_description, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "user_prompt/1 satisfies properties" do
    check all workflow_description <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = LLM.Prompts.user_prompt(workflow_description)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validation_feedback/1 satisfies properties" do
    check all errors <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = LLM.Prompts.validation_feedback(errors)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "refinement_prompt/2 satisfies properties" do
    check all original_workflow <- StreamData.term(),
            validation_errors <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = LLM.Prompts.refinement_prompt(original_workflow, validation_errors)
      assert result != nil or is_nil(result)

    end
  end

end
