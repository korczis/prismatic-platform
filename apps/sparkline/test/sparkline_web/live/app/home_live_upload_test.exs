defmodule SparklineWeb.App.HomeLiveUploadTest do
  use SparklineWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "image upload handling" do
    test "handles analyze click while upload is in progress without crashing", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      # Set content text
      lv
      |> form("#analysis-form", %{content: "Test content", platform: "x"})
      |> render_change()

      # Start file upload (simulated as not done)
      file =
        file_input(lv, "#analysis-form", :image, [
          %{
            name: "test.png",
            content: <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>,
            type: "image/png"
          }
        ])

      # Render the file input (starts upload)
      render_upload(file, "test.png", 10)

      # Click analyze while upload is at 10%
      # This should NOT crash - instead should show flash message
      html =
        lv
        |> form("#analysis-form", %{content: "Test content", platform: "x"})
        |> render_submit()

      # Assert no crash and flash message shown
      assert html =~ "Uploading image... please wait." or
               html =~ "Uploading image" or
               html =~ "please wait"

      # Complete the upload
      render_upload(file, "test.png", 100)

      # Analysis should auto-trigger after upload completes
      # Wait a bit for async processing
      Process.sleep(100)

      # Get updated HTML
      html = render(lv)

      # Should either be analyzing or have completed
      assert html =~ "Analyzing" or html =~ "Analysis Result" or html =~ "Verdict"
    end

    test "analyzes immediately when no image is selected", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      # Submit form with just text content (no image)
      html =
        lv
        |> form("#analysis-form", %{content: "Test content for analysis", platform: "x"})
        |> render_submit()

      # Should immediately start analyzing
      assert html =~ "Analyzing" or html =~ "Analysis Result"
    end

    test "handles completed upload correctly", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      # Set content
      lv
      |> form("#analysis-form", %{content: "Test with image", platform: "x"})
      |> render_change()

      # Upload file completely
      file =
        file_input(lv, "#analysis-form", :image, [
          %{
            name: "complete.png",
            content: <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>,
            type: "image/png"
          }
        ])

      render_upload(file, "complete.png", 100)

      # Now analyze should work without issues
      html =
        lv
        |> form("#analysis-form", %{content: "Test with image", platform: "x"})
        |> render_submit()

      # Should be analyzing or completed
      assert html =~ "Analyzing" or html =~ "Analysis Result"
    end

    test "clears pending state on clear_result", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/app")

      # Start an upload
      file =
        file_input(lv, "#analysis-form", :image, [
          %{
            name: "test.png",
            content: <<0x89, 0x50, 0x4E, 0x47>>,
            type: "image/png"
          }
        ])

      render_upload(file, "test.png", 50)

      # Try to analyze (sets pending)
      lv
      |> form("#analysis-form", %{content: "Test", platform: "x"})
      |> render_submit()

      # Clear result should reset everything
      render_click(lv, "clear_result")

      html = render(lv)

      # Should be back to initial state
      assert html =~ "Analyze Content"
      refute html =~ "Uploading image"
      refute html =~ "Analyzing"
    end
  end
end
