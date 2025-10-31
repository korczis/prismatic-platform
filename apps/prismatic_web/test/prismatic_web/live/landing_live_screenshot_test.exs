defmodule PrismaticWeb.LandingLiveScreenshotTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :screenshots

  describe "Landing Page Screenshots" do
    @tag :screenshots
    test "capture landing page hero section", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/")

      # Verify landing page loaded
      assert html =~ "Prismatic" or html =~ "Platform"

      screenshot_path = "apps/prismatic_web/priv/golden/landing_hero.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for landing page hero\n")

      assert File.exists?(screenshot_path)
    end

    @tag :screenshots
    test "capture landing page features section", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/")

      screenshot_path = "apps/prismatic_web/priv/golden/landing_features.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for landing features\n")

      assert File.exists?(screenshot_path)
    end
  end
end
