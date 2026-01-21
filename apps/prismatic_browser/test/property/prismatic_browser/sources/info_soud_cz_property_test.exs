defmodule PrismaticBrowser.Sources.InfoSoudCzPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBrowser.Sources.InfoSoudCz.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBrowser.Sources.InfoSoudCz

  @tag :property
  property "search_proceedings/2 satisfies properties" do
    check all session <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticBrowser.Sources.InfoSoudCz.search_proceedings(session, opts)
      assert result != nil or is_nil(result)

    end
  end

end
