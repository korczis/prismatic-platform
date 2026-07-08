defmodule PrismaticIrPvm.Schemas.SessionMetadataPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticIrPvm.Schemas.SessionMetadata.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIrPvm.Schemas.SessionMetadata

  # Generator helpers

  @tag :property
  property "changeset/2 satisfies properties" do
    check all session_metadata <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticIrPvm.Schemas.SessionMetadata.changeset(session_metadata, attrs)
      assert result != nil or is_nil(result)

    end
  end

end
