defmodule PrismaticWeb.Blog.ContentProcessor do
  @moduledoc """
  Blog content processing pipeline for markdown rendering and glossary term auto-linking.

  Processes raw markdown blog content through:
  1. Glossary term detection and auto-linking
  2. MDEx-based markdown rendering
  3. Heading anchor generation
  4. Table of contents extraction

  ## Usage

      {html, toc} = ContentProcessor.render_with_toc(content, glossary_terms)
      html = ContentProcessor.render(content, glossary_terms)
  """

  require Logger

  @heading_regex ~r{<(h[1-6])(?:\s+[^>]*)?>(.+?)</\1>}is

  @doc """
  Render blog markdown content to HTML with glossary auto-linking.

  Detects glossary terms in the markdown and converts them to links
  before rendering through MDEx. Returns raw HTML string (not Phoenix.HTML.safe).

  ## Parameters

    - `content` - Raw markdown string
    - `glossary_slugs` - List of glossary term slugs to auto-link

  ## Examples

      iex> html = ContentProcessor.render("## Hello\\n\\nWorld", [])
      iex> html =~ "Hello"
      true
  """
  @spec render(String.t(), [String.t()]) :: String.t()
  def render(content, glossary_slugs \\ []) when is_binary(content) do
    content
    |> auto_link_glossary_terms(glossary_slugs)
    |> render_markdown()
    |> add_heading_ids()
  end

  @doc """
  Render blog markdown content and extract table of contents.

  Returns a tuple of `{html, toc}` where toc is a list of heading maps
  with `:level`, `:id`, and `:text` keys.

  ## Parameters

    - `content` - Raw markdown string
    - `glossary_slugs` - List of glossary term slugs to auto-link

  ## Examples

      iex> {html, toc} = ContentProcessor.render_with_toc("## Intro\\nText", [])
      iex> is_binary(html) and is_list(toc)
      true
  """
  @spec render_with_toc(String.t(), [String.t()]) :: {String.t(), [map()]}
  def render_with_toc(content, glossary_slugs \\ []) when is_binary(content) do
    html = render(content, glossary_slugs)
    toc = extract_toc(html)
    {html, toc}
  end

  @doc """
  Auto-link glossary terms found in markdown content.

  Scans markdown content for known glossary terms and wraps the first
  occurrence of each term in a markdown link to the glossary page.
  Skips terms inside code blocks, headings, and existing links.

  ## Parameters

    - `content` - Raw markdown string
    - `glossary_slugs` - List of glossary term slugs to detect and link

  ## Examples

      iex> ContentProcessor.auto_link_glossary_terms("Learn about OTP", ["otp"])
      "Learn about [OTP](/glossary/otp)"
  """
  @spec auto_link_glossary_terms(String.t(), [String.t()]) :: String.t()
  def auto_link_glossary_terms(content, []), do: content

  def auto_link_glossary_terms(content, glossary_slugs) when is_binary(content) do
    term_map = build_term_map(glossary_slugs)

    if term_map == %{} do
      content
    else
      {lines, _in_code} =
        content
        |> String.split("\n")
        |> Enum.map_reduce(false, fn line, in_code_block ->
          cond do
            String.starts_with?(String.trim(line), "```") and in_code_block ->
              {line, false}

            String.starts_with?(String.trim(line), "```") ->
              {line, true}

            in_code_block ->
              {line, true}

            skip_line?(line) ->
              {line, false}

            true ->
              {link_terms_in_line(line, term_map), false}
          end
        end)

      Enum.join(lines, "\n")
    end
  end

  @doc """
  Extract all glossary slugs that are available in the system.

  Attempts to load glossary terms from the registry. Returns an empty
  list if the registry is unavailable.
  """
  @spec available_glossary_slugs() :: [String.t()]
  def available_glossary_slugs do
    case safe_list_glossary_terms() do
      terms when is_list(terms) ->
        Enum.map(terms, fn
          %{slug: slug} -> slug
          %{"slug" => slug} -> slug
          %{id: id} -> id
          %{"id" => id} -> id
          _ -> nil
        end)
        |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end

  # Markdown rendering

  defp render_markdown(content) do
    case PrismaticWeb.Markdown.to_html(content) do
      {:ok, html} ->
        html

      {:error, reason} ->
        # Intentional behavior change vs the old Earmark error branch (which
        # returned Earmark's partial best-effort HTML): on parser failure we
        # deliberately fall back to the ESCAPED source text. A parse failure on
        # a security-relevant pipeline must never emit half-parsed markup.
        Logger.warning("[ContentProcessor] markdown rendering failed: #{inspect(reason)}")
        escaped = content |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
        "<pre>#{escaped}</pre>"
    end
  end

  defp add_heading_ids(html) do
    Regex.replace(@heading_regex, html, fn _full, tag, text ->
      id = slugify(text)
      ~s(<#{tag} id="#{id}">#{text}</#{tag}>)
    end)
  end

  defp extract_toc(html) do
    Regex.scan(@heading_regex, html)
    |> Enum.map(fn
      [_full, tag, text] ->
        level =
          case tag do
            "h1" -> 1
            "h2" -> 2
            "h3" -> 3
            "h4" -> 4
            "h5" -> 5
            "h6" -> 6
            _ -> 2
          end

        %{level: level, id: slugify(text), text: strip_html(text)}

      _ ->
        nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp slugify(text) do
    text
    |> strip_html()
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.trim()
    |> String.replace(~r/\s+/, "-")
  end

  defp strip_html(text) do
    Regex.replace(~r/<[^>]+>/, text, "")
  end

  # Glossary linking internals

  defp safe_list_glossary_terms do
    if Code.ensure_loaded?(Prismatic.Glossary.TermRegistry) do
      try do
        Prismatic.Glossary.TermRegistry.list_terms([])
      rescue
        _e in [ArgumentError, RuntimeError, UndefinedFunctionError, ErlangError] ->
          []
      catch
        :exit, _reason -> []
      end
    else
      []
    end
  end

  defp build_term_map(slugs) do
    slugs
    |> Enum.flat_map(fn slug ->
      display = slug_to_display(slug)
      upcase = String.upcase(display)

      # For short single-word slugs, also match fully uppercased (acronyms like ETS, OTP)
      if String.length(slug) <= 5 and not String.contains?(slug, "-") do
        [{display, slug}, {upcase, slug}]
      else
        [{display, slug}, {String.capitalize(display), slug}]
      end
    end)
    |> Map.new()
  end

  defp slug_to_display(slug) do
    slug
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp skip_line?(line) do
    trimmed = String.trim(line)

    String.starts_with?(trimmed, "#") or
      String.starts_with?(trimmed, "|--") or
      String.starts_with?(trimmed, "|-") or
      trimmed == "" or
      trimmed == "---"
  end

  defp link_terms_in_line(line, term_map) do
    sorted_terms =
      term_map
      |> Map.keys()
      |> Enum.sort_by(&String.length/1, :desc)

    Enum.reduce(sorted_terms, line, fn term, acc ->
      if String.contains?(acc, term) and not already_linked?(acc, term) do
        replace_first_occurrence(acc, term, Map.fetch!(term_map, term))
      else
        acc
      end
    end)
  end

  defp already_linked?(line, term) do
    Regex.match?(~r/\[([^\]]*#{Regex.escape(term)}[^\]]*)\]\(/, line) or
      Regex.match?(~r/`[^`]*#{Regex.escape(term)}[^`]*`/, line)
  end

  defp replace_first_occurrence(line, term, slug) do
    escaped = Regex.escape(term)

    case Regex.run(~r|(?<![[\w/])#{escaped}(?![]\w/])|, line, return: :index) do
      [{start, len}] ->
        before = String.slice(line, 0, start)
        matched = String.slice(line, start, len)
        after_text = String.slice(line, (start + len)..-1//1)
        "#{before}[#{matched}](/glossary/#{slug})#{after_text}"

      _ ->
        line
    end
  end
end
