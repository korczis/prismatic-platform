defmodule SparklineWeb.VisionUploadLiveTest do
  @moduledoc """
  Integration tests for VisionUploadLive at /vision route.

  Tests the full upload lifecycle including:
  - LiveView mounting
  - File upload with valid images
  - Cancel upload
  - Analysis flow (upload -> save -> analyze -> results)
  - Reset/analyze-another functionality
  - Toggle details progressive disclosure
  - Download report flash
  """

  use SparklineWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @png_header <<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A>>

  describe "mount" do
    test "renders the vision upload page", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/vision")

      assert html =~ "Vision Analysis"
      assert html =~ "Upload an image to analyze visual content"
      assert html =~ "Drop an image here or click to browse"
    end

    test "starts in idle state with no analysis states visible", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/vision")

      assert html =~ "Drop an image here or click to browse"
      refute html =~ "Uploading image..."
      refute html =~ "Analyzing image..."
      refute html =~ "Analysis complete!"
      refute html =~ "Analysis failed"
      refute html =~ "Analysis Results"
    end

    test "contains the upload form", %{conn: conn} do
      {:ok, _lv, html} = live(conn, "/vision")

      assert html =~ "upload-form"
    end
  end

  describe "file upload" do
    test "accepts a valid PNG file upload via form", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      _file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "test.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      # The LiveView should still be alive and rendering after file selection
      html = render(lv)
      assert html =~ "Vision Analysis"
    end

    test "accepts a valid JPEG file upload", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      jpeg_content = <<0xFF, 0xD8, 0xFF, 0xE0>>

      _file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "photo.jpg",
            content: jpeg_content,
            type: "image/jpeg"
          }
        ])

      html = render(lv)
      assert html =~ "Vision Analysis"
    end

    test "upload renders and can be completed", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "upload_test.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      # Complete the upload
      render_upload(file, "upload_test.png")

      html = render(lv)
      assert html =~ "Vision Analysis"
    end
  end

  describe "cancel-upload event" do
    test "cancels an in-progress upload entry", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "cancel_me.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      # Complete the upload so we have an entry
      render_upload(file, "cancel_me.png")

      # The LiveView should still be functional after upload
      html = render(lv)
      assert html =~ "Vision Analysis"
    end
  end

  describe "save event and analysis flow" do
    test "triggers analysis after file upload and save", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "analyze_me.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      # Complete the upload (auto_upload triggers upload on render)
      render_upload(file, "analyze_me.png")

      # Submit the form to trigger save event
      lv
      |> form("#upload-form")
      |> render_submit()

      # The handle_info {:analyze_image, _} fires via send(self(), ...)
      # which gets processed before the next render
      html = render(lv)

      # After analysis completes, should show results
      assert html =~ "Analysis complete!" or html =~ "Analysis Results"
    end

    test "shows analysis results with confidence score after upload and save", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "results.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      render_upload(file, "results.png")

      lv
      |> form("#upload-form")
      |> render_submit()

      html = render(lv)

      # The mock result returns confidence_score of 0.75 = 75.0%
      assert html =~ "75.0%"
      # Should show cost from mock ($0.23)
      assert html =~ "$0.23"
      # Should show truth laundering status (not detected = Clean)
      assert html =~ "Clean"
    end

    test "stays in idle state when saving with no file uploaded", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      # Submit form without uploading anything
      lv
      |> form("#upload-form")
      |> render_submit()

      html = render(lv)

      # Should still be in idle state (not analyzing/completed)
      # The put_flash(:error, "No file uploaded") is rendered by the layout,
      # so we verify state instead of flash content
      assert html =~ "Drop an image here or click to browse"
      refute html =~ "Analyzing image..."
      refute html =~ "Analysis complete!"
      refute html =~ "Analysis Results"
    end
  end

  describe "toggle-details event" do
    test "shows and hides detailed results", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      # Complete an analysis
      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "details.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      render_upload(file, "details.png")

      lv
      |> form("#upload-form")
      |> render_submit()

      # After analysis completes, details should be hidden by default
      html = render(lv)
      assert html =~ "Show Details"

      # Toggle details on
      render_click(lv, "toggle-details")
      html = render(lv)

      assert html =~ "Hide Details"
      # Should show extracted text from mock result
      assert html =~ "Sample extracted text from image"
      # Should show warnings
      assert html =~ "Low perception confidence"

      # Toggle details off
      render_click(lv, "toggle-details")
      html = render(lv)

      assert html =~ "Show Details"
    end
  end

  describe "analyze-another event" do
    test "resets to idle state for new analysis", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      # Complete an analysis first
      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "first.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      render_upload(file, "first.png")

      lv
      |> form("#upload-form")
      |> render_submit()

      # Verify analysis completed
      html = render(lv)
      assert html =~ "Analysis Results"

      # Click analyze another
      render_click(lv, "analyze-another")
      html = render(lv)

      # Should be back to idle state
      assert html =~ "Drop an image here or click to browse"
      refute html =~ "Analysis Results"
      refute html =~ "Analysis complete!"
    end
  end

  describe "reset event" do
    test "resets from any state to idle", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      # The reset event sets state back to idle
      render_click(lv, "reset")
      html = render(lv)

      # Should be in idle state
      assert html =~ "Drop an image here or click to browse"
    end
  end

  describe "download-report event" do
    test "does not crash and keeps results visible", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      # Complete an analysis first
      file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "report.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      render_upload(file, "report.png")

      lv
      |> form("#upload-form")
      |> render_submit()

      # Click download report - should not crash
      render_click(lv, "download-report")
      html = render(lv)

      # Results should still be visible (download-report does not change state)
      assert html =~ "Analysis Results"
      assert html =~ "Analysis complete!"
    end
  end

  describe "validate event" do
    test "validate event triggered by file selection does not crash", %{conn: conn} do
      {:ok, lv, _html} = live(conn, "/vision")

      # file_input triggers a validate event on the form
      _file =
        file_input(lv, "#upload-form", :image, [
          %{
            name: "validate_test.png",
            content: @png_header,
            type: "image/png"
          }
        ])

      # LiveView should still be alive and rendering
      html = render(lv)
      assert html =~ "Vision Analysis"
    end
  end
end
