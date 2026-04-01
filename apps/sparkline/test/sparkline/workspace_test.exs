defmodule Sparkline.WorkspaceTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Workspace)
  end
end
