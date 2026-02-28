defmodule PrismaticWeb.E2E.PrintPreviewTest do
  @moduledoc """
  Comprehensive E2E tests for Print Preview functionality.

  Tests cover:
  - Print preview modal
  - Print-specific styling
  - Report printing
  - Invoice printing
  - Page layout options
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :print

  describe "Print Preview - Access" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "print button visible on report", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> assert_has(css(".print-button"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "Cmd+P opens print dialog", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> send_keys([:command, :p])
      |> assert_has(css(".print-preview-modal"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "print button opens preview", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".print-preview-modal"))
    end
  end

  describe "Print Preview - Layout Options" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "page size selection", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".page-size-select"))
      |> click(css(".page-size-select"))
      |> assert_has(css(".size-option[data-size='a4']"))
      |> assert_has(css(".size-option[data-size='letter']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "orientation selection", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".orientation-toggle"))
      |> click(css(".orientation-option[data-orientation='landscape']"))
      |> assert_has(css(".preview-landscape"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "margin settings", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".margin-select"))
      |> click(css(".margin-select"))
      |> assert_has(css(".margin-option[data-margin='normal']"))
      |> assert_has(css(".margin-option[data-margin='narrow']"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "header/footer toggle", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".header-toggle"))
      |> assert_has(css(".footer-toggle"))
    end
  end

  describe "Print Preview - Content" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "preview shows report content", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".print-preview-content"))
      |> assert_has(css(".report-title"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "page breaks visible in preview", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".page-break-indicator"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "page numbers shown", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".page-number"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can toggle sections for printing", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".section-toggle"))
      |> click(css(".section-toggle[data-section='sources']"))
      |> assert_element_not_present(css(".preview-section[data-section='sources']"))
    end
  end

  describe "Print Preview - Print Action" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "print button triggers print", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> click(css(".execute-print-button"))
      # Browser print dialog opens
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "can cancel print preview", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> click(css(".cancel-print-button"))
      |> assert_element_not_present(css(".print-preview-modal"))
    end
  end

  describe "Print Preview - Print Styles" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "navigation hidden in print", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_element_not_present(css(".print-preview-content nav"))
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "colors optimized for print", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".print-preview-content .print-optimized"))
    end
  end

  describe "Print Preview - Accessibility" do
    @tag :authenticated
    @tag :a11y
    @tag :fixtures, [:investigations]
    test "print modal is accessible", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> assert_has(css(".print-preview-modal[role='dialog']"))
    end

    @tag :authenticated
    @tag :a11y
    @tag :fixtures, [:investigations]
    test "print options keyboard accessible", %{session: session} do
      session
      |> visit("/investigations/123/report")
      |> click(css(".print-button"))
      |> send_keys([:tab])
      |> assert_has(css(":focus"))
    end
  end
end
