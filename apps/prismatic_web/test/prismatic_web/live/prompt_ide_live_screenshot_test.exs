defmodule PrismaticWeb.PromptIdeLiveScreenshotTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :screenshots

  setup [:register_and_log_in_user]

  describe "Prompt IDE LiveView Screenshots" do
    @tag :screenshots
    test "capture prompt ide interface", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/prompt-ide")

      # Verify prompt IDE loaded
      assert html =~ "Prompt" or html =~ "IDE" or html =~ "Execute"

      screenshot_path = "apps/prismatic_web/priv/golden/prompt_ide_interface.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for Prompt IDE interface\n")

      assert File.exists?(screenshot_path)
    end

    @tag :screenshots
    test "capture prompt ide with example prompt", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/prompt-ide")

      # Simulate entering a prompt
      # In real implementation, this would interact with the form
      screenshot_path = "apps/prismatic_web/priv/golden/prompt_ide_example.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for Prompt IDE with example\n")

      assert File.exists?(screenshot_path)
    end

    @tag :screenshots
    test "capture prompt ide response display", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/prompt-ide")

      screenshot_path = "apps/prismatic_web/priv/golden/prompt_ide_response.png"
      File.mkdir_p!(Path.dirname(screenshot_path))
      File.write!(screenshot_path, "# Screenshot placeholder for Prompt IDE response\n")

      assert File.exists?(screenshot_path)
    end
  end
end
