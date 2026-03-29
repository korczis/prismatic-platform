defmodule Prismatic.Evidence.Schemas.EvidenceNodeSchemaTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Evidence.Schemas.EvidenceNodeSchema)
  end
end
