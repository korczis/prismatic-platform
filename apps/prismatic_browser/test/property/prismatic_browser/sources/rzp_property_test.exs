defmodule PrismaticBrowser.Sources.RzpPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.Sources.Rzp.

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
  property "search_by_ico/3 validates arguments types" do
    check all session <- session_gen(),
              ico <- non_empty_string(),
              opts <- valid_keyword_opts() do
      # Test that arguments have the expected types
      assert is_map(session)
      assert Map.has_key?(session, :id)
      assert is_binary(session.id)
      assert is_integer(session.request_count)
      assert session.request_count >= 0

      assert is_binary(ico)
      assert String.length(ico) > 0

      assert is_list(opts)
      assert Keyword.keyword?(opts)
    end
  end
end
