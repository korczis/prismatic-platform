defmodule Prismatic.AIBridge.SchemasTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Schemas

  test "exposes versioned request/response schemas" do
    assert Schemas.version() == "1.0.0"
    assert %{"type" => "object"} = Schemas.handoff_request()
    assert %{"type" => "object"} = Schemas.handoff_response()
  end

  test "both schemas declare required fields" do
    # A schema with no required list would validate anything, which would make
    # HandoffProtocol's rejection tests pass for the wrong reason.
    assert is_list(Schemas.handoff_request()["required"])
    assert Schemas.handoff_request()["required"] != []
    assert is_list(Schemas.handoff_response()["required"])
    assert Schemas.handoff_response()["required"] != []
  end
end
