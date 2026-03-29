defmodule Prismatic.Accounts.TrackingKeysTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.Accounts.TrackingKeys)
  end
end
