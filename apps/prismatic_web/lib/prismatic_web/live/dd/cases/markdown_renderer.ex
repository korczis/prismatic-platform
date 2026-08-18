defmodule PrismaticWeb.DD.Cases.Helpers.MarkdownRenderer do
  @moduledoc """
  Markdown → HTML rendering with XSS sanitization.

  Two public functions:

    * `render_markdown/1` returns a raw HTML string from a markdown
      source. On parse failure it returns the source escaped inside a
      `<pre>` block — never raises.
    * `render_markdown_safe/1` wraps `render_markdown/1` and strips
      script/iframe/style/link tags + neutralises `on*=` attributes
      before returning a `Phoenix.HTML.raw/1` safe value. This is the
      function templates should call.

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 2). Pure — no
  socket or assigns dependency. The XSS sanitization preserves the
  original CRITICAL SECURITY FIX intent verbatim.
  """

  require Logger

  @spec render_markdown(any()) :: String.t()
  def render_markdown(nil), do: ""
  def render_markdown(""), do: ""

  def render_markdown(content) do
    case PrismaticWeb.Markdown.to_html(content) do
      {:ok, html} ->
        html

      {:error, _reason} ->
        escaped =
          content
          |> Phoenix.HTML.html_escape()
          |> Phoenix.HTML.safe_to_string()

        "<pre>#{escaped}</pre>"
    end
  end

  @spec render_markdown_safe(any()) :: Phoenix.HTML.safe()
  def render_markdown_safe(nil), do: Phoenix.HTML.raw("")
  def render_markdown_safe(""), do: Phoenix.HTML.raw("")

  def render_markdown_safe(content) do
    content
    |> render_markdown()
    |> sanitize_html()
    |> Phoenix.HTML.raw()
  rescue
    # ZERO:RESCUE_OK — XSS sanitization fallback must never raise from a render path.
    e in [ArgumentError, RuntimeError] ->
      Logger.error("Markdown rendering failed: #{Exception.message(e)}")
      content |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string() |> Phoenix.HTML.raw()
  end

  @doc """
  Second-pass HTML sanitization (defence in depth).

  This module's `render_markdown/1` runs MDEx with the SAFE default
  (`render: [unsafe_: false]`), so raw HTML is already omitted before this
  pass runs — regex sanitization is NOT the primary security boundary here,
  only belt-and-braces against a parser bug or a future accidental switch
  to `unsafe_: true`. (The `unsafe_: true` renderer in
  `PrismaticWeb.Content.MarkdownRenderer` is a separate module with its own
  trusted-content contract.) Public so tests can exercise the sanitizer
  directly.
  """
  @spec sanitize_html(String.t()) :: String.t()
  def sanitize_html(html) when is_binary(html) do
    html
    |> String.replace(~r{<script[^>]*>.*?</script>}is, "")
    |> String.replace(~r{<iframe[^>]*>.*?</iframe>}is, "")
    |> String.replace(~r{<style[^>]*>.*?</style>}is, "")
    |> String.replace(~r{<link[^>]*/?>}is, "")
    |> String.replace(~r/\bon\w+\s*=/i, "data-blocked=")
    |> String.replace(~r/\b(href|src)(\s*=\s*['"]?)\s*(javascript|data|vbscript):/i, "\\1\\2blocked:")
  end
end
