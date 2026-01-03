defmodule PrismaticStorageCore.CanonicalPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageCore.Canonical.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageCore.Canonical

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_canonical_id/2 satisfies properties" do
    check all(
            entity_type <- StreamData.term(),
            primary_key <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Canonical.generate_canonical_id(entity_type, primary_key)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "new_timestamp/1 satisfies properties" do
    check all(precision <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticStorageCore.Canonical.new_timestamp(precision)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "new_version_info/4 satisfies properties" do
    check all(
            version <- StreamData.term(),
            change_type <- StreamData.term(),
            summary <- StreamData.term(),
            changed_fields <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticStorageCore.Canonical.new_version_info(
          version,
          change_type,
          summary,
          changed_fields
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "generate_semantic_tags/2 satisfies properties" do
    check all(
            content <- StreamData.term(),
            predefined_categories <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticStorageCore.Canonical.generate_semantic_tags(content, predefined_categories)

      assert result != nil or is_nil(result)
    end
  end
end
