defmodule Mix.Tasks.Test.Supreme.IntegrationRunnerTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "module" do
    test "module exists" do
      assert Code.ensure_loaded?(Mix.Tasks.Test.Supreme.IntegrationRunner)
    end
  end
end
