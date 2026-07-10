defmodule Mix.Tasks.Api.DeployTest do
  use ExUnit.Case

  test "api.deploy task module exists" do
    assert Code.ensure_loaded?(Mix.Tasks.Api.Deploy)
  end
end
