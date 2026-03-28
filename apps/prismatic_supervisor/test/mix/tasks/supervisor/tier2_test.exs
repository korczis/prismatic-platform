defmodule Mix.Tasks.Supervisor.Tier2Test do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(Mix.Tasks.Supervisor.Tier2)
    end
  end
end
