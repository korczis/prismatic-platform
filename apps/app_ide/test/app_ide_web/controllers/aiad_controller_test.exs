defmodule AppIdeWeb.AIADControllerTest do
  use ExUnit.Case, async: true

  alias AppIdeWeb.AIADController

  describe "module existence" do
    test "AIADController module exists" do
      assert Code.ensure_loaded?(AppIdeWeb.AIADController)
    end

    test "exports expected functions" do
      exports = AIADController.__info__(:functions)

      assert {:stats, 2} in exports
      assert {:list_resources, 2} in exports
      assert {:list_by_type, 2} in exports
      assert {:show_resource, 2} in exports
      assert {:search, 2} in exports
      assert {:rescan, 2} in exports
      assert {:quality, 2} in exports
      assert {:sessions, 2} in exports
    end
  end
end
