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
    opts = %Earmark.Options{
      code_class_prefix: "language-",
      smartypants: true,
      gfm_tables: true,
      breaks: false,
      footnotes: true,
      sub_sup: true
    }

    case Earmark.as_html(content, opts) do
      {:ok, html, _warnings} ->
        html

      {:error, _html, _errors} ->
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
    html = render_markdown(content)

    safe_html =
      html
      |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "")
      |> String.replace(~r/<iframe[^>]*>.*?<\/iframe>/is, "")
      |> String.replace(~r/<style[^>]*>.*?<\/style>/is, "")
      |> String.replace(~r/<link[^>]*\/?>/is, "")
      |> String.replace(~r/\bon\w+\s*=/i, "data-blocked=")

    Phoenix.HTML.raw(safe_html)
  rescue
    # ZERO:RESCUE_OK — XSS sanitization fallback must never raise from a render path.
    e in [ArgumentError, RuntimeError] ->
      Logger.error("Markdown rendering failed: #{Exception.message(e)}")
      content |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string() |> Phoenix.HTML.raw()
  end
end
