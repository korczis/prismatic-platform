defmodule PrismaticWeb.Markdown do
  @moduledoc """
  Thin wrapper around `MDEx` — the platform-wide markdown → HTML entrypoint.

  Introduced by the earmark → mdex migration (earmark is retired and
  vulnerable). All prismatic_web call sites go through this module so the
  shared extension/render defaults live in exactly one place.

  Defaults mirror the GFM-flavoured option sets previously spread across the
  Earmark call sites: tables, strikethrough, autolink, tasklists, footnotes,
  superscript, subscript and smart punctuation. Raw HTML in the source is escaped by
  default (`render: [unsafe_: false]`); pass `render: [unsafe_: true]` only
  where a downstream sanitizer demonstrably handles the output.
  """

  @default_opts [
    extension: [
      table: true,
      strikethrough: true,
      autolink: true,
      tasklist: true,
      footnotes: true,
      superscript: true,
      subscript: true
    ],
    parse: [smart: true]
  ]

  @doc """
  Render markdown to HTML.

  Returns `{:ok, html}` or `{:error, reason}`. Options are merged over the
  module defaults (one level deep, per option group).

  ## Examples

      iex> PrismaticWeb.Markdown.to_html("# Hello")
      {:ok, "<h1>Hello</h1>"}
  """
  @spec to_html(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def to_html(markdown, opts \\ []) when is_binary(markdown) do
    case MDEx.to_html(markdown, merge_opts(opts)) do
      {:ok, html} -> {:ok, String.trim_trailing(html)}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Render markdown to HTML, raising on failure.

  ## Examples

      iex> PrismaticWeb.Markdown.to_html!("*hi*")
      "<p><em>hi</em></p>"
  """
  @spec to_html!(String.t(), keyword()) :: String.t()
  def to_html!(markdown, opts \\ []) when is_binary(markdown) do
    markdown |> MDEx.to_html!(merge_opts(opts)) |> String.trim_trailing()
  end

  @doc """
  Render markdown to HTML without ever raising — for template/render paths.

  On parser failure the ESCAPED source is returned inside a `<pre>` block,
  so a malformed document degrades visibly instead of crashing a LiveView
  render.

  ## Examples

      iex> PrismaticWeb.Markdown.to_html_safe("*hi*")
      "<p><em>hi</em></p>"
  """
  @spec to_html_safe(String.t() | nil, keyword()) :: String.t()
  def to_html_safe(markdown, opts \\ [])
  def to_html_safe(nil, _opts), do: ""

  def to_html_safe(markdown, opts) when is_binary(markdown) do
    case to_html(markdown, opts) do
      {:ok, html} ->
        html

      {:error, _reason} ->
        escaped =
          markdown |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()

        "<pre>#{escaped}</pre>"
    end
  end

  @spec merge_opts(keyword()) :: keyword()
  defp merge_opts(opts) do
    Keyword.merge(@default_opts, opts, fn _group, defaults, overrides ->
      if Keyword.keyword?(defaults) and Keyword.keyword?(overrides) do
        Keyword.merge(defaults, overrides)
      else
        overrides
      end
    end)
  end
end
