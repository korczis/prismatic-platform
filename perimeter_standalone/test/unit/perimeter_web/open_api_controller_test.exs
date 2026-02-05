defmodule PrismaticPerimeterWeb.OpenAPIControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.OpenAPIController

  describe "init/1" do
    test "returns opts unchanged" do
      assert OpenAPIController.init([]) == []
      assert OpenAPIController.init(foo: :bar) == [foo: :bar]
    end
  end
end
