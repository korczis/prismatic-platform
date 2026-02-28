defmodule PrismaticPerimeterWeb.DocsControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.DocsController

  describe "init/1" do
    test "returns opts unchanged" do
      assert DocsController.init([]) == []
      assert DocsController.init(foo: :bar) == [foo: :bar]
    end
  end
end
