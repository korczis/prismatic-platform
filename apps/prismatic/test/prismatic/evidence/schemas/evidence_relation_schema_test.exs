defmodule Prismatic.Evidence.Schemas.EvidenceRelationSchemaTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Evidence.Schemas.EvidenceRelationSchema)
  end
end
