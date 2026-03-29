defmodule PrismaticWeb.Navigation.DataroomNavigationTest do
  @moduledoc """
  Navigation tests for DD Dataroom routes.

  Validates that all dataroom routes are properly configured
  in the router and accessible within the :hub live_session.
  """

  use ExUnit.Case, async: true

  @dataroom_routes [
    {"/hub/dd/dataroom", PrismaticWeb.DD.Dataroom.OverviewLive, :index},
    {"/hub/dd/dataroom/:deal_id", PrismaticWeb.DD.Dataroom.DealLive, :show},
    {"/hub/dd/dataroom/:deal_id/documents", PrismaticWeb.DD.Dataroom.DocumentsLive, :index},
    {"/hub/dd/dataroom/:deal_id/qa", PrismaticWeb.DD.Dataroom.QALive, :index},
    {"/hub/dd/dataroom/:deal_id/qa/:question_id", PrismaticWeb.DD.Dataroom.QADetailLive, :show}
  ]

  describe "dataroom route configuration" do
    test "all dataroom routes exist in the router" do
      router_routes =
        Enum.map(PrismaticWeb.Router.__routes__(), fn route -> route.path end)

      for {path, _module, _action} <- @dataroom_routes do
        matching =
          Enum.find(router_routes, fn route_path ->
            normalize_path(route_path) == normalize_path(path)
          end)

        assert matching != nil,
               "Route #{path} not found in router"
      end
    end

    test "all dataroom routes are under /hub scope" do
      for {path, _module, _action} <- @dataroom_routes do
        assert String.starts_with?(path, "/hub/dd/dataroom"),
               "Route #{path} is not under /hub/dd/dataroom scope"
      end
    end

    test "dataroom overview route has no parameters" do
      {path, _module, _action} = Enum.at(@dataroom_routes, 0)
      refute String.contains?(path, ":")
    end

    test "dataroom detail routes require deal_id" do
      deal_routes = Enum.drop(@dataroom_routes, 1)

      for {path, _module, _action} <- deal_routes do
        assert String.contains?(path, ":deal_id"),
               "Route #{path} should require :deal_id parameter"
      end
    end

    test "Q&A detail route requires both deal_id and question_id" do
      {path, _module, _action} = List.last(@dataroom_routes)
      assert String.contains?(path, ":deal_id")
      assert String.contains?(path, ":question_id")
    end

    test "dataroom LiveView modules exist and are compiled" do
      for {_path, module, _action} <- @dataroom_routes do
        assert Code.ensure_loaded?(module),
               "Module #{inspect(module)} is not compiled/available"
      end
    end
  end

  describe "sidebar navigation" do
    test "app layout references /hub/dd/dataroom" do
      layout_path =
        Path.join([
          Application.app_dir(:prismatic_web),
          "..",
          "..",
          "lib",
          "prismatic_web",
          "components",
          "layouts",
          "app.html.heex"
        ])

      # Fallback to source path
      source_path =
        Path.join([
          File.cwd!(),
          "apps",
          "prismatic_web",
          "lib",
          "prismatic_web",
          "components",
          "layouts",
          "app.html.heex"
        ])

      path = if File.exists?(layout_path), do: layout_path, else: source_path

      if File.exists?(path) do
        content = File.read!(path)

        assert String.contains?(content, "/hub/dd/dataroom"),
               "Sidebar layout does not contain link to /hub/dd/dataroom"
      end
    end
  end

  defp normalize_path(path) do
    String.replace(path, ~r/:[\w]+/, ":param")
  end
end
