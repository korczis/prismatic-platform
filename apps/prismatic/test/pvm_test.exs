defmodule PVMTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(PVM)
  end
end
