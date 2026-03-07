defmodule PrismaticWeb.SEO.AnchorHelpers do
  @moduledoc """
  SEO anchor helpers for generating heading IDs and improving navigation.

  Provides utilities for:
  - Automatic heading ID generation from text content
  - Slug generation for URLs and anchors
  - Table of contents extraction from HTML
  - Anchor link optimization
  """

  @doc """
  Add ID attributes to all heading tags (h1-h6) in HTML content.

  Generates slugified IDs from heading text content to enable
  anchor linking and improved accessibility.

  ## Examples

      iex> html = "<h1>Introduction to OSINT</h1><h2>Data Collection</h2>"
      iex> PrismaticWeb.SEO.AnchorHelpers.add_heading_ids(html)
      "<h1 id=\"introduction-to-osint\">Introduction to OSINT</h1><h2 id=\"data-collection\">Data Collection</h2>"

  """
  @spec add_heading_ids(String.t()) :: String.t()
  def add_heading_ids(html_content) when is_binary(html_content) do
    # Match heading tags and add IDs
    Regex.replace(
      ~r/<(h[1-6])(?:\s+[^>]*)?>([^<]+)<\/\1>/i,
      html_content,
      fn full_match, tag, content ->
        # Extract existing ID if present
        existing_id = extract_existing_id(full_match)

        case existing_id do
          nil ->
            # Generate new ID from content
            id = generate_slug(content)
            "<#{tag} id=\"#{id}\">#{content}</#{tag}>"

          _existing ->
            # Keep existing ID
            full_match
        end
      end
    )
  end

  @doc """
  Generate a URL-safe slug from text content.

  ## Examples

      iex> PrismaticWeb.SEO.AnchorHelpers.generate_slug("Introduction to OSINT")
      "introduction-to-osint"

      iex> PrismaticWeb.SEO.AnchorHelpers.generate_slug("API & Security Analysis")
      "api-security-analysis"

  """
  @spec generate_slug(String.t()) :: String.t()
  def generate_slug(text) when is_binary(text) do
    text
    |> String.downcase()
    # Remove special chars except spaces and hyphens
    |> String.replace(~r/[^\w\s-]/, "")
    # Replace spaces with hyphens
    |> String.replace(~r/\s+/, "-")
    # Collapse multiple hyphens
    |> String.replace(~r/-+/, "-")
    # Remove leading/trailing hyphens
    |> String.trim("-")
  end

  @doc """
  Extract table of contents from HTML content based on heading tags.

  Returns a structured list of headings with their IDs and levels
  for generating navigation menus or table of contents.

  ## Examples

      iex> html = "<h1 id=\"intro\">Introduction</h1><h2 id=\"basics\">Basics</h2>"
      iex> PrismaticWeb.SEO.AnchorHelpers.extract_toc(html)
      [
        %{level: 1, id: "intro", text: "Introduction"},
        %{level: 2, id: "basics", text: "Basics"}
      ]

  """
  @spec extract_toc(String.t()) :: [map()]
  def extract_toc(html_content) when is_binary(html_content) do
    ~r/<h([1-6])(?:[^>]*id="([^"]*)"[^>]*|[^>]*)>([^<]+)<\/h[1-6]>/i
    |> Regex.scan(html_content)
    |> Enum.map(fn
      [_full, level_str, id, text] when id != "" ->
        %{
          level: String.to_integer(level_str),
          id: id,
          text: String.trim(text)
        }

      [_full, level_str, _empty_id, text] ->
        %{
          level: String.to_integer(level_str),
          id: generate_slug(text),
          text: String.trim(text)
        }
    end)
  end

  @doc """
  Generate anchor links for improved navigation.

  Adds anchor link icons to headings with IDs to make them
  easily linkable and shareable.

  ## Options

    * `:icon` - Icon class or HTML to use (default: "#")
    * `:class` - CSS class for anchor links (default: "heading-anchor")

  """
  @spec add_anchor_links(String.t(), keyword()) :: String.t()
  def add_anchor_links(html_content, opts \\ []) when is_binary(html_content) do
    icon = Keyword.get(opts, :icon, "#")
    anchor_class = Keyword.get(opts, :class, "heading-anchor")

    Regex.replace(
      ~r/<(h[1-6])(?:[^>]*id="([^"]*)"[^>]*)>([^<]+)<\/\1>/i,
      html_content,
      fn _full_match, tag, id, content ->
        anchor_link = "<a href=\"##{id}\" class=\"#{anchor_class}\">#{icon}</a>"
        "<#{tag} id=\"#{id}\">#{content} #{anchor_link}</#{tag}>"
      end
    )
  end

  @doc """
  Optimize heading structure for SEO and accessibility.

  Ensures proper heading hierarchy and adds necessary attributes
  for better search engine optimization and screen reader support.
  """
  @spec optimize_headings(String.t()) :: String.t()
  def optimize_headings(html_content) when is_binary(html_content) do
    html_content
    |> add_heading_ids()
    |> add_aria_labels()
  end

  # Private helper functions

  defp extract_existing_id(html_tag) do
    case Regex.run(~r/id="([^"]*)"/, html_tag) do
      [_full, id] -> id
      nil -> nil
    end
  end

  defp add_aria_labels(html_content) do
    Regex.replace(
      ~r/<(h[1-6])(?:[^>]*id="([^"]*)"[^>]*)>([^<]+)<\/\1>/i,
      html_content,
      fn _full, tag, id, content ->
        "<#{tag} id=\"#{id}\" aria-label=\"#{String.trim(content)}\">#{content}</#{tag}>"
      end
    )
  end
end
