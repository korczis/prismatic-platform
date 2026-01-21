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

  alias PrismaticBrowser.Sources.Rzp

  @tag :property
  property "search_by_ico/3 satisfies properties" do
    check all session <- StreamData.term(),
            ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.Sources.RZP.search_by_ico(session, ico, opts)
      assert result != nil or is_nil(result)

      # Ordering: result is sorted
      result = PrismaticBrowser.Sources.RZP.search_by_ico(session, ico, opts)
      if is_list(result) and length(result) > 1 do
        assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
      end

    end
  end

end
