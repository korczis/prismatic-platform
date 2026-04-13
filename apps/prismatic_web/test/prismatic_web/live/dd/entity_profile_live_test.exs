defmodule PrismaticWeb.DD.EntityProfileLiveTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.EntityProfileLive

  test "module loaded" do
    assert Code.ensure_loaded?(EntityProfileLive)
  end

  test "route is registered in router" do
    routes = PrismaticWeb.Router.__routes__()

    profile_route =
      Enum.find(routes, fn route ->
        route.path =~ "entities" and route.path =~ "profile"
      end)

    assert profile_route, "Entity profile route /hub/dd/entities/:id/profile not found"
  end
end
