defmodule Sparkline.Accounts.WorkspaceRepositoryTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Sparkline.Accounts.WorkspaceRepository)
  end
end
