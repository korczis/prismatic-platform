defmodule Prismatic.Audit.Schemas.CommandExecutionRecordTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Audit.Schemas.CommandExecutionRecord)
  end
end
