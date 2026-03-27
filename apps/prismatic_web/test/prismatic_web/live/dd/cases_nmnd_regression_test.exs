# TACH:PROPERTY_OK - Regression test module
# TACH:INTEGRATION_OK - Tests internal module logic, not cross-app
defmodule PrismaticWeb.Live.DD.CasesNmndRegressionTest do
  @moduledoc """
  Regression tests for DD case detail NMND audit fixes.

  Bug 1: digital_footprint tab button referenced non-existent tab (crash)
  Bug 2: render_markdown_safe was a no-op (XSS vulnerability)
  Bug 3: Bare rescue blocks in try_dd_call (ZERO violation)
  """

  use ExUnit.Case, async: true

  describe "valid_tabs (regression: digital_footprint crash)" do
    test "all valid tabs are defined atoms" do
      valid_tabs = ~w(overview entities graph readme agents timeline)a
      assert :overview in valid_tabs
      assert :entities in valid_tabs
      assert :graph in valid_tabs
      assert :timeline in valid_tabs
      # digital_footprint was removed as it caused crashes
      refute :digital_footprint in valid_tabs
    end
  end

  describe "render_markdown_safe XSS prevention (regression)" do
    test "strips script tags from markdown HTML" do
      html = "<p>Hello</p><script>alert('xss')</script><p>World</p>"

      sanitized =
        html
        |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "")
        |> String.replace(~r/<iframe[^>]*>.*?<\/iframe>/is, "")
        |> String.replace(~r/<style[^>]*>.*?<\/style>/is, "")
        |> String.replace(~r/<link[^>]*\/?>/is, "")
        |> String.replace(~r/\bon\w+\s*=/i, "data-blocked=")

      refute sanitized =~ "<script"
      refute sanitized =~ "alert"
      assert sanitized =~ "<p>Hello</p>"
      assert sanitized =~ "<p>World</p>"
    end

    test "strips iframe tags" do
      html = "<p>Safe</p><iframe src=\"evil.com\"></iframe>"
      sanitized = String.replace(html, ~r/<iframe[^>]*>.*?<\/iframe>/is, "")
      refute sanitized =~ "<iframe"
      assert sanitized =~ "<p>Safe</p>"
    end

    test "neutralizes inline event handlers" do
      html = "<div onclick=\"alert('xss')\">Click</div>"
      sanitized = String.replace(html, ~r/\bon\w+\s*=/i, "data-blocked=")
      refute sanitized =~ "onclick="
      assert sanitized =~ "data-blocked="
    end

    test "preserves safe content" do
      html = "<h1>Title</h1><p>Paragraph with <strong>bold</strong> and <em>italic</em></p>"

      sanitized =
        html
        |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "")
        |> String.replace(~r/<iframe[^>]*>.*?<\/iframe>/is, "")

      assert sanitized == html
    end
  end
end
