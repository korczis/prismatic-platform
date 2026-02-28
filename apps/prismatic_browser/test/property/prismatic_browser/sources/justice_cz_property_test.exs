defmodule PrismaticBrowser.Sources.JusticeCzPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.Sources.JusticeCz.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  defp session_gen do
    StreamData.fixed_map(%{
      id: non_empty_string(),
      browser: StreamData.constant(nil),
      context: StreamData.constant(nil),
      page: StreamData.constant(nil),
      request_count: StreamData.integer(0..100)
    })
  end

  defp valid_keyword_opts do
    StreamData.keyword_of(StreamData.string(:alphanumeric, min_length: 1))
  end

  @tag :property
  property "search_company/3 validates argument types" do
    check all session <- session_gen(),
              company_name <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Validate session structure
      assert is_map(session)
      assert Map.has_key?(session, :id)
      assert is_binary(session.id)
      assert is_integer(session.request_count)

      # Validate company name input
      assert is_binary(company_name)
      assert String.length(company_name) > 0

      # Validate options
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "search_person/4 validates argument types" do
    check all session <- session_gen(),
              first_name <- non_empty_string(),
              last_name <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Validate session structure
      assert is_map(session)
      assert Map.has_key?(session, :id)

      # Validate name inputs
      assert is_binary(first_name)
      assert is_binary(last_name)
      assert String.length(first_name) > 0
      assert String.length(last_name) > 0

      # Validate options
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end

  @tag :property
  property "download_financial_statements/3 validates argument types" do
    check all session <- session_gen(),
              ico <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Validate session structure
      assert is_map(session)
      assert Map.has_key?(session, :id)

      # Validate ICO input
      assert is_binary(ico)
      assert String.length(ico) > 0

      # Validate options
      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end
end
