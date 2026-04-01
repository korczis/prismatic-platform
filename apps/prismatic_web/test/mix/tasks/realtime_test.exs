defmodule Mix.Tasks.RealtimeTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Realtime)
  end
end
