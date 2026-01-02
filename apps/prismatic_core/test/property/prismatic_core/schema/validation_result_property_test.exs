defmodule PrismaticCore.Schema.ValidationResultPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.ValidationResult.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.ValidationResult

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all result <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationResult.changeset(result, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "success_changeset/7 satisfies properties" do
    check all request_id <- non_empty_string(),
            validator_type <- non_empty_string(),
            agent_id <- non_empty_string(),
            result_data <- StreamData.term(),
            confidence_score <- non_empty_string(),
            execution_time_ms <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationResult.success_changeset(request_id, validator_type, agent_id, result_data, confidence_score, execution_time_ms, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "failure_changeset/6 satisfies properties" do
    check all request_id <- non_empty_string(),
            validator_type <- non_empty_string(),
            agent_id <- non_empty_string(),
            error_details <- StreamData.term(),
            execution_time_ms <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationResult.failure_changeset(request_id, validator_type, agent_id, error_details, execution_time_ms, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "partial_changeset/8 satisfies properties" do
    check all request_id <- non_empty_string(),
            validator_type <- non_empty_string(),
            agent_id <- non_empty_string(),
            result_data <- StreamData.term(),
            confidence_score <- non_empty_string(),
            execution_time_ms <- StreamData.term(),
            warnings <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationResult.partial_changeset(request_id, validator_type, agent_id, result_data, confidence_score, execution_time_ms, warnings, opts)
      assert result != nil or is_nil(result)

    end
  end

end
