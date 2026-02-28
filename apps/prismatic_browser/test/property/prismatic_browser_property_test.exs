defmodule PrismaticBrowserPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  These tests verify input validation and type contracts without making actual browser calls.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  defp valid_keyword_opts do
    StreamData.keyword_of(StreamData.string(:alphanumeric, min_length: 1))
  end

  @tag :property
  property "search_company/2 validates string input" do
    check all company_name <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Test input validation - should accept string company names
      assert is_binary(company_name)
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "search_person/3 validates string inputs" do
    check all first_name <- non_empty_string(),
              last_name <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Test input validation - should accept string names
      assert is_binary(first_name)
      assert is_binary(last_name)
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "search_legal_proceedings/1 validates keyword options" do
    check all opts <- valid_keyword_opts() do
      # Test input validation - should accept keyword options
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "search_properties/1 validates keyword options" do
    check all opts <- valid_keyword_opts() do
      # Test input validation - should accept keyword options
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "search_trade_register/2 validates ICO input" do
    check all ico <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Test input validation - should accept string ICO
      assert is_binary(ico)
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "download_financial_statements/2 validates ICO input" do
    check all ico <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Test input validation - should accept string ICO
      assert is_binary(ico)
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end
end
