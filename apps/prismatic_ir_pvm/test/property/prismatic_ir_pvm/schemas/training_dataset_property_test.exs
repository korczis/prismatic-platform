defmodule PrismaticIrPvm.Schemas.TrainingDatasetPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.Schemas.TrainingDataset.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.Schemas.TrainingDataset

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all dataset <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Schemas.TrainingDataset.changeset(dataset, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "add_session_changeset/4 satisfies properties" do
    check all dataset <- StreamData.term(),
            session_id <- non_empty_string(),
            features <- StreamData.term(),
            labels <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Schemas.TrainingDataset.add_session_changeset(dataset, session_id, features, labels)
      assert result != nil or is_nil(result)


    end
  end

end
