defmodule Prismatic.MCP.ResultEnvelopeTest do
  @moduledoc "Smoke contract test — full coverage tracked in Issue #1765."
  use ExUnit.Case, async: true

  test "module loads" do
    assert Code.ensure_loaded?(Prismatic.MCP.ResultEnvelope)
  end
end
