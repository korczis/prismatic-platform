defmodule AppIdeWeb.RootLayoutStylesheetTest do
  @moduledoc """
  The IDE pages are styled by the compiled Tailwind stylesheet built in `apps/app_ide/assets`
  (`npm run build|deploy`), not by the Tailwind Play CDN that compiled the page in the browser,
  and the Flowbite script comes from the same pinned package instead of a CDN.
  """

  use AppIdeWeb.ConnCase, async: true

  @assets Path.expand("../../../assets", __DIR__)

  test "the root layout links the local stylesheet and script, never a CDN", %{conn: conn} do
    html = conn |> get("/ide") |> html_response(200)

    assert html =~ ~r{<link[^>]+href="/assets/app\.css[^"]*"}
    assert html =~ ~r{<script[^>]+src="/assets/flowbite\.min\.js[^"]*"}
    refute html =~ "cdn.tailwindcss.com"
    refute html =~ "tailwind.config ="
    refute html =~ "npm/flowbite@"
  end

  test "the npm scripts build the files the layout links, from pinned versions" do
    package = @assets |> Path.join("package.json") |> File.read!() |> Jason.decode!()
    scripts = package["scripts"]

    for script <- ["build", "deploy", "watch"] do
      assert scripts[script] =~ "--input css/app.css"
      assert scripts[script] =~ "--output ../priv/static/assets/app.css"
    end

    assert scripts["deploy"] =~ "--minify"

    assert scripts["vendor"] =~
             "flowbite/dist/flowbite.min.js ../priv/static/assets/flowbite.min.js"

    assert package["devDependencies"] == %{"flowbite" => "2.5.2", "tailwindcss" => "3.4.13"}
    assert File.regular?(Path.join(@assets, "package-lock.json"))
  end

  test "the tailwind config scans the IDE templates and registers the Flowbite plugin" do
    config = File.read!(Path.join(@assets, "tailwind.config.js"))

    assert config =~ "'../lib/**/*.{ex,heex}'"
    assert config =~ "require('flowbite/plugin')"
    assert config =~ "./node_modules/flowbite/**/*.js"
    assert config =~ "darkMode: 'class'"
  end
end
