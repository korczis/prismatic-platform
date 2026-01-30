defmodule PrismaticPerimeterWeb.HealthControllerTest do
  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.HealthController

  describe "init/1" do
    test "returns opts unchanged" do
      assert HealthController.init([]) == []
      assert HealthController.init(foo: :bar) == [foo: :bar]
    end
  end
end
