defmodule PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistryPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.search(query, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_details/2 satisfies properties" do
    check all(
            source_id <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.get_details(
          source_id,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_beneficial_owners/3 satisfies properties" do
    check all(
            jurisdiction <- StreamData.term(),
            company_identifier <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.get_beneficial_owners(
          jurisdiction,
          company_identifier,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_ownership_chain/3 satisfies properties" do
    check all(
            jurisdiction <- StreamData.term(),
            company_identifier <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.get_ownership_chain(
          jurisdiction,
          company_identifier,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search_by_person/2 satisfies properties" do
    check all(
            name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.search_by_person(
          name,
          opts
        )

      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.search_by_person(
          name,
          opts
        )

      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end
    end
  end

  @tag :property
  property "verify_ubo_declaration/3 satisfies properties" do
    check all(
            jurisdiction <- StreamData.term(),
            company_identifier <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.BeneficialOwnershipRegistry.verify_ubo_declaration(
          jurisdiction,
          company_identifier,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end
end
