defmodule PrismaticWeb.Content.ContentLoader do
  @moduledoc """
  Loads and renders content pages from Zola-style Markdown files.

  Scans `sites/promo/content/` for `.md` files, parses TOML frontmatter
  (`+++` delimited), and renders the body via `MarkdownRenderer`.

  Results are cached via `ContentCache` for sub-millisecond repeated lookups.

  ## Frontmatter Format

  Zola uses TOML frontmatter delimited by `+++`:

      +++
      title = "My Page"
      description = "A page description"
      template = "page.html"
      +++

      # Markdown body starts here

  ## Usage

      {:ok, page} = ContentLoader.load("/about")
      # page.title, page.description, page.html, page.path

      pages = ContentLoader.list_pages()
      # [{"/about", %{title: ..., description: ...}}, ...]

  """

  alias PrismaticWeb.Content.MarkdownRenderer
  alias PrismaticWeb.SEO.ContentCache

  require Logger

  @cache_ttl 3600
  @content_root "sites/promo/content"

  @type page :: %{
          path: String.t(),
          slug: String.t(),
          title: String.t(),
          description: String.t(),
          template: String.t(),
          extra: map(),
          raw: String.t(),
          html: Phoenix.HTML.safe()
        }

  @doc """
  Loads and renders a content page by its URL path.

  Maps URL paths to Zola content files:
  - `/about` → `sites/promo/content/about/_index.md` or `about.md`
  - `/developers/community` → `sites/promo/content/developers/community/_index.md`
  - `/` → `sites/promo/content/_index.md`

  Returns `{:ok, page}` or `{:error, :not_found}`.

  ## Examples

      iex> ContentLoader.load("/about")
      {:ok, %{title: _, html: _, path: "/about"}}

      iex> ContentLoader.load("/nonexistent-path-xyz")
      {:error, :not_found}

  """
  @spec load(String.t()) :: {:ok, page()} | {:error, :not_found}
  def load(path) do
    cache_key = "content_page:#{path}"

    ContentCache.get_or_compute("content_loader", cache_key, @cache_ttl, fn ->
      do_load(path)
    end)
    |> case do
      {:ok, %{}} = result -> result
      {:error, _} = err -> err
      # ContentCache wraps in {:ok, val} when value is already {:ok/error, _}
      {:ok, inner} when is_tuple(inner) -> inner
      other -> other
    end
  end

  @doc """
  Lists all available content pages by scanning the content directory.

  Returns a list of `{path, metadata}` tuples where metadata includes
  title and description (frontmatter only, no body rendered).

  ## Examples

      iex> pages = ContentLoader.list_pages()
      iex> is_list(pages)
      true

  """
  @spec list_pages() :: [{String.t(), map()}]
  def list_pages do
    content_root = resolve_content_root()

    if File.dir?(content_root) do
      scan_directory(content_root, content_root)
    else
      Logger.warning("[ContentLoader] Content root not found: #{content_root}")
      []
    end
  end

  # Private

  defp do_load(path) do
    content_root = resolve_content_root()
    candidates = candidates_for_path(content_root, path)

    case Enum.find_value(candidates, &find_file/1) do
      nil ->
        {:error, :not_found}

      file_path ->
        parse_and_render(file_path, path)
    end
  end

  # Generate candidate file paths for a given URL path
  defp candidates_for_path(root, "/") do
    [
      Path.join(root, "_index.md"),
      Path.join(root, "index.md")
    ]
  end

  defp candidates_for_path(root, path) do
    # Strip leading slash and split
    relative = String.trim_leading(path, "/")
    segments = String.split(relative, "/", trim: true)

    base = Path.join([root | segments])

    [
      # e.g. sites/promo/content/about/_index.md
      Path.join(base, "_index.md"),
      # e.g. sites/promo/content/about/index.md
      Path.join(base, "index.md"),
      # e.g. sites/promo/content/about.md
      base <> ".md"
    ]
  end

  defp find_file(path) do
    if File.regular?(path), do: path, else: nil
  end

  defp parse_and_render(file_path, url_path) do
    case File.read(file_path) do
      {:ok, raw} ->
        {frontmatter, body} = split_frontmatter(raw)
        meta = parse_toml_frontmatter(frontmatter)

        html = MarkdownRenderer.render(body, theme: :dark)

        page = %{
          path: url_path,
          slug: url_path |> String.trim_leading("/") |> String.replace("/", "-"),
          title: Map.get(meta, "title", title_from_path(url_path)),
          description: Map.get(meta, "description", ""),
          template: Map.get(meta, "template", "page.html"),
          extra: Map.get(meta, "extra", %{}),
          raw: body,
          html: html
        }

        {:ok, page}

      {:error, reason} ->
        Logger.error("[ContentLoader] Failed to read #{file_path}: #{inspect(reason)}")
        {:error, :not_found}
    end
  end

  # Splits Zola TOML frontmatter from body.
  # Frontmatter is between +++ delimiters.
  defp split_frontmatter(content) do
    case String.split(content, "+++", parts: 3) do
      [_, frontmatter, body] ->
        {String.trim(frontmatter), String.trim(body)}

      _ ->
        # No frontmatter — treat whole content as body
        {"", String.trim(content)}
    end
  end

  # Minimal TOML parser that handles simple key = "value" pairs and [sections].
  # For Zola frontmatter we only need title, description, template.
  defp parse_toml_frontmatter(""), do: %{}

  defp parse_toml_frontmatter(toml) do
    lines = String.split(toml, "\n")

    {result, _section} =
      Enum.reduce(lines, {%{}, nil}, fn line, {acc, section} ->
        line = String.trim(line)

        cond do
          # Skip comments and empty
          line == "" or String.starts_with?(line, "#") ->
            {acc, section}

          # [section] header
          String.match?(line, ~r/^\[.+\]$/) ->
            section_name = line |> String.trim_leading("[") |> String.trim_trailing("]")
            {acc, section_name}

          # key = "value" or key = value
          String.contains?(line, "=") ->
            [key | rest] = String.split(line, "=", parts: 2)
            key = String.trim(key)
            value_raw = rest |> Enum.join("=") |> String.trim()
            value = parse_toml_value(value_raw)

            full_key = if section, do: "#{section}.#{key}", else: key
            {Map.put(acc, full_key, value), section}

          true ->
            {acc, section}
        end
      end)

    result
  end

  defp parse_toml_value("\"" <> rest) do
    # Quoted string
    rest |> String.trim_trailing("\"")
  end

  defp parse_toml_value("'" <> rest) do
    # Single-quoted string
    rest |> String.trim_trailing("'")
  end

  defp parse_toml_value("true"), do: true
  defp parse_toml_value("false"), do: false

  defp parse_toml_value(val) do
    # Try integer, fall back to string
    case Integer.parse(val) do
      {n, ""} -> n
      _ -> String.trim(val, "\"")
    end
  end

  defp title_from_path("/"), do: "Prismatic Platform"

  defp title_from_path(path) do
    path
    |> String.split("/")
    |> List.last()
    |> String.replace("-", " ")
    |> String.capitalize()
  end

  defp resolve_content_root do
    # Try app directory first (works in production)
    app_root = Application.app_dir(:prismatic_web, "../../..") |> Path.expand()
    promo_content = Path.join(app_root, @content_root)

    if File.dir?(promo_content) do
      promo_content
    else
      # Fallback: relative to CWD (works in dev with `mix phx.server`)
      Path.join(File.cwd!(), @content_root)
    end
  end

  # Recursively scan content directory for .md files
  defp scan_directory(root, base) do
    case File.ls(root) do
      {:ok, entries} ->
        Enum.flat_map(entries, fn entry ->
          full = Path.join(root, entry)

          cond do
            File.dir?(full) ->
              scan_directory(full, base)

            String.ends_with?(entry, ".md") ->
              relative = Path.relative_to(full, base)
              url_path = md_path_to_url(relative)
              [{url_path, %{file: full}}]

            true ->
              []
          end
        end)

      {:error, _} ->
        []
    end
  end

  defp md_path_to_url(relative_path) do
    relative_path
    |> String.replace(~r/_?index\.md$/, "")
    |> String.replace(".md", "")
    |> String.trim_trailing("/")
    |> then(fn p -> if p == "", do: "/", else: "/" <> p end)
  end
end
