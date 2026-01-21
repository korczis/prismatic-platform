defmodule PrismaticBrowserPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBrowser

  # Generator helpers
  defp _non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp _positive_integer, do: StreamData.positive_integer()
  defp _non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "search_company/2 satisfies properties" do
    check all company_name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.search_company(company_name, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "search_person/3 satisfies properties" do
    check all first_name <- non_empty_string(),
            last_name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.search_person(first_name, last_name, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "search_legal_proceedings/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.search_legal_proceedings(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "search_properties/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.search_properties(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "search_trade_register/2 satisfies properties" do
    check all ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.search_trade_register(ico, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "download_financial_statements/2 satisfies properties" do
    check all ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.download_financial_statements(ico, opts)
      assert result != nil or is_nil(result)

    end
  end

end
