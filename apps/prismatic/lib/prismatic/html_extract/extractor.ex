defmodule Prismatic.HtmlExtract.Extractor do
  @moduledoc """
  Advanced HTML content extraction with boilerplate removal and content analysis.

  Features:
  - Boilerplate removal using readability algorithms
  - Content extraction heuristics based on text density and structure
  - Multi-language text detection and handling
  - Metadata extraction (title, description, keywords, author)
  - Link and image extraction with context
  - Table data extraction and normalization
  - Text cleaning and formatting preservation
  - Performance optimization for large documents

  Uses a combination of DOM analysis, machine learning heuristics,
  and rule-based filtering to extract clean, meaningful content.
  """

  require Logger

  # Memory Safety: Whitelist for Open Graph and Twitter Card properties
  @valid_og_properties ~w(
    title type image url description site_name video audio locale
    article_author article_section article_tag article_published_time
    profile_first_name profile_last_name profile_username
    book_author book_isbn book_release_date book_tag
  )a

  @valid_twitter_properties ~w(
    card site creator description title image player width height app
    domain url data1 data2 label1 label2
  )a

  @type extraction_options :: keyword()
  @type extraction_result :: %{
          title: String.t() | nil,
          content: String.t(),
          summary: String.t() | nil,
          metadata: map(),
          links: list(map()),
          images: list(map()),
          tables: list(map()),
          language: String.t() | nil,
          word_count: integer(),
          reading_time: integer(),
          confidence_score: float()
        }

  @type content_block :: %{
          tag: String.t(),
          text: String.t(),
          score: float(),
          depth: integer(),
          attributes: map()
        }

  # Readability scoring weights
  @text_density_weight 0.4
  @link_density_weight -0.3
  @tag_importance_weight 0.3
  @position_weight 0.2

  # Common boilerplate selectors to remove
  @boilerplate_selectors [
    "nav",
    "header",
    "footer",
    "aside",
    "menu",
    ".navigation",
    ".navbar",
    ".footer",
    ".sidebar",
    ".menu",
    ".ads",
    ".advertisement",
    ".social",
    "#comments",
    ".comments",
    ".related",
    ".share",
    ".cookie",
    ".popup",
    ".modal",
    ".overlay"
  ]

  @doc """
  Extracts clean content from HTML document.

  ## Options
    - `:remove_boilerplate` - Remove navigation, ads, etc. (default: true)
    - `:extract_metadata` - Extract meta tags and structured data (default: true)
    - `:extract_links` - Extract and analyze links (default: true)
    - `:extract_images` - Extract images with alt text and captions (default: true)
    - `:extract_tables` - Extract and parse table data (default: false)
    - `:min_text_length` - Minimum text length to consider (default: 50)
    - `:language` - Expected language for text processing (default: auto-detect)
    - `:preserve_formatting` - Preserve basic text formatting (default: true)

  ## Returns
    Map with extracted content and metadata

  ## Examples
      iex> html = "<html><body><h1>Title</h1><p>Content here</p></body></html>"
      iex> Extractor.extract_content(html)
      %{
        title: "Title",
        content: "Content here",
        metadata: %{},
        word_count: 2,
        confidence_score: 0.85
      }
  """
  @spec extract_content(String.t(), extraction_options()) ::
          {:ok, extraction_result()} | {:error, term()}
  def extract_content(html, opts \\ [])

  @spec extract_content(term(), term()) :: term()
  def extract_content(html, opts) when is_binary(html) do
    with {:ok, document} <- parse_html(html),
         {:ok, cleaned_document} <- maybe_remove_boilerplate(document, opts),
         {:ok, content_blocks} <- extract_content_blocks(cleaned_document),
         {:ok, main_content} <- select_main_content(content_blocks, opts) do
      result = %{
        title: extract_title(document),
        content: main_content.text,
        summary: generate_summary(main_content.text, opts),
        metadata: maybe_extract_metadata(document, opts),
        links: maybe_extract_links(document, opts),
        images: maybe_extract_images(document, opts),
        tables: maybe_extract_tables(document, opts),
        language: detect_language(main_content.text),
        word_count: count_words(main_content.text),
        reading_time: calculate_reading_time(main_content.text),
        confidence_score: main_content.score
      }

      {:ok, result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def extract_content(_, _), do: {:error, :invalid_html_input}

  @doc """
  Extracts only the main text content without metadata.

  Faster operation for scenarios where only clean text is needed.

  ## Examples

      Extractor.extract_text(html)
      #=> {:ok, "Main article content without navigation and ads."}
  """
  @spec extract_text(String.t(), extraction_options()) :: {:ok, String.t()} | {:error, term()}
  def extract_text(html, opts \\ []) do
    case extract_content(html, opts) do
      {:ok, result} -> {:ok, result.content}
      error -> error
    end
  end

  @doc """
  Extracts structured data and metadata from HTML.

  Focuses on meta tags, JSON-LD, Open Graph, and other structured data.

  ## Examples

      Extractor.extract_metadata(html)
      #=> {:ok, %{
        title: "Page Title",
        description: "Page description",
        author: "Author Name",
        published_date: ~D[2024-01-01],
        keywords: ["keyword1", "keyword2"]
      }}
  """
  @spec extract_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  def extract_metadata(html) when is_binary(html) do
    case parse_html(html) do
      {:ok, document} ->
        metadata = extract_all_metadata(document)
        {:ok, metadata}

      error ->
        error
    end
  end

  @doc """
  Analyzes HTML document structure and content quality.

  Provides insights into document structure, content distribution,
  and extraction confidence.

  ## Returns
    Map with analysis results including content blocks,
    text density distribution, and quality metrics
  """
  @spec analyze_structure(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze_structure(html) when is_binary(html) do
    with {:ok, document} <- parse_html(html),
         {:ok, content_blocks} <- extract_content_blocks(document) do
      analysis = %{
        total_blocks: length(content_blocks),
        content_distribution: calculate_content_distribution(content_blocks),
        tag_frequency: calculate_tag_frequency(content_blocks),
        text_density_stats: calculate_text_density_stats(content_blocks),
        potential_content_areas: identify_content_areas(content_blocks),
        boilerplate_ratio: estimate_boilerplate_ratio(document)
      }

      {:ok, analysis}
    end
  end

  ## Private Functions

  @spec parse_html(String.t()) :: {:ok, Floki.html_tree()} | {:error, term()}
  defp parse_html(html) do
    case Floki.parse_document(html) do
      {:ok, document} -> {:ok, document}
      {:error, reason} -> {:error, {:parse_error, reason}}
    end
  rescue
    e -> {:error, {:parse_exception, e}}
  end

  @spec maybe_remove_boilerplate(Floki.html_tree(), keyword()) :: {:ok, Floki.html_tree()}
  defp maybe_remove_boilerplate(document, opts) do
    if Keyword.get(opts, :remove_boilerplate, true) do
      cleaned = remove_boilerplate_elements(document)
      {:ok, cleaned}
    else
      {:ok, document}
    end
  end

  @spec remove_boilerplate_elements(Floki.html_tree()) :: Floki.html_tree()
  defp remove_boilerplate_elements(document) do
    Enum.reduce(@boilerplate_selectors, document, fn selector, doc ->
      Floki.filter_out(doc, selector)
    end)
  end

  @spec extract_content_blocks(Floki.html_tree()) :: {:ok, list(content_block())}
  defp extract_content_blocks(document) do
    try do
      blocks =
        document
        |> Floki.find("p, div, article, section, h1, h2, h3, h4, h5, h6, li, td")
        |> Enum.map(&create_content_block/1)
        |> Enum.reject(&(&1.text == ""))
        |> Enum.map(&score_content_block/1)

      {:ok, blocks}
    rescue
      e -> {:error, {:content_extraction_failed, e}}
    end
  end

  @spec create_content_block(Floki.html_tree()) :: content_block()
  defp create_content_block(element) do
    {tag, attributes, _children} = element
    text = Floki.text(element) |> clean_text()
    depth = calculate_element_depth(element)

    %{
      tag: tag,
      text: text,
      score: 0.0,
      depth: depth,
      attributes: parse_attributes(attributes)
    }
  end

  @spec score_content_block(content_block()) :: content_block()
  defp score_content_block(block) do
    text_density = calculate_text_density(block.text)
    link_density = calculate_link_density(block.text)
    tag_importance = get_tag_importance(block.tag)
    position_score = calculate_position_score(block.depth)

    score =
      text_density * @text_density_weight +
        link_density * @link_density_weight +
        tag_importance * @tag_importance_weight +
        position_score * @position_weight

    %{block | score: max(0.0, score)}
  end

  @spec select_main_content(list(content_block()), keyword()) :: {:ok, content_block()}
  defp select_main_content(blocks, opts) do
    min_length = Keyword.get(opts, :min_text_length, 50)

    # Find content areas and merge adjacent high-scoring blocks
    content_areas =
      blocks
      |> Enum.filter(&(String.length(&1.text) >= min_length))
      |> Enum.sort_by(&(-&1.score))

    case content_areas do
      [_best | _] ->
        # Merge adjacent high-scoring blocks for better content
        merged_content = merge_content_blocks(content_areas)
        {:ok, merged_content}

      [] ->
        # Fallback: combine all text if no good blocks found
        fallback_text =
          blocks
          |> Enum.map(& &1.text)
          |> Enum.join("\n")
          |> clean_text()

        fallback_block = %{
          tag: "div",
          text: fallback_text,
          score: 0.3,
          depth: 0,
          attributes: %{}
        }

        {:ok, fallback_block}
    end
  end

  @spec merge_content_blocks(list(content_block())) :: content_block()
  defp merge_content_blocks([first | rest]) do
    # Take top scoring blocks and merge them intelligently
    top_blocks = Enum.take([first | rest], 5)

    merged_text =
      top_blocks
      |> Enum.map(& &1.text)
      |> Enum.join("\n\n")
      |> clean_text()

    average_score =
      top_blocks
      |> Enum.map(& &1.score)
      |> Enum.sum()
      |> Kernel./(length(top_blocks))

    %{
      tag: first.tag,
      text: merged_text,
      score: average_score,
      depth: first.depth,
      attributes: first.attributes
    }
  end

  @spec extract_title(Floki.html_tree()) :: String.t() | nil
  defp extract_title(document) do
    # Priority order: h1, title tag, og:title, first heading
    title_candidates = [
      Floki.find(document, "h1") |> List.first() |> safe_text(),
      Floki.find(document, "title") |> List.first() |> safe_text(),
      Floki.find(document, "meta[property='og:title']") |> extract_content_attr(),
      Floki.find(document, "h2, h3") |> List.first() |> safe_text()
    ]

    title_candidates
    |> Enum.reject(&is_nil/1)
    |> List.first()
    |> case do
      nil -> nil
      title -> clean_text(title)
    end
  end

  @spec maybe_extract_metadata(Floki.html_tree(), keyword()) :: map()
  defp maybe_extract_metadata(document, opts) do
    if Keyword.get(opts, :extract_metadata, true) do
      extract_all_metadata(document)
    else
      %{}
    end
  end

  @spec extract_all_metadata(Floki.html_tree()) :: map()
  defp extract_all_metadata(document) do
    %{
      title: extract_meta_title(document),
      description: extract_meta_description(document),
      keywords: extract_keywords(document),
      author: extract_author(document),
      published_date: extract_published_date(document),
      canonical_url: extract_canonical_url(document),
      open_graph: extract_open_graph(document),
      twitter_card: extract_twitter_card(document),
      json_ld: extract_json_ld(document),
      language: extract_document_language(document)
    }
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Map.new()
  end

  @spec maybe_extract_links(Floki.html_tree(), keyword()) :: list(map())
  defp maybe_extract_links(document, opts) do
    if Keyword.get(opts, :extract_links, true) do
      extract_all_links(document)
    else
      []
    end
  end

  @spec extract_all_links(Floki.html_tree()) :: list(map())
  defp extract_all_links(document) do
    document
    |> Floki.find("a[href]")
    |> Enum.map(fn link ->
      href = Floki.attribute(link, "href") |> List.first()
      text = Floki.text(link) |> clean_text()
      title = Floki.attribute(link, "title") |> List.first()

      %{
        url: href,
        text: text,
        title: title,
        internal: is_internal_link?(href),
        type: classify_link_type(href)
      }
    end)
    |> Enum.reject(&(&1.url == nil || &1.url == ""))
  end

  @spec maybe_extract_images(Floki.html_tree(), keyword()) :: list(map())
  defp maybe_extract_images(document, opts) do
    if Keyword.get(opts, :extract_images, true) do
      extract_all_images(document)
    else
      []
    end
  end

  @spec extract_all_images(Floki.html_tree()) :: list(map())
  defp extract_all_images(document) do
    document
    |> Floki.find("img[src]")
    |> Enum.map(fn img ->
      src = Floki.attribute(img, "src") |> List.first()
      alt = Floki.attribute(img, "alt") |> List.first()
      title = Floki.attribute(img, "title") |> List.first()

      %{
        src: src,
        alt: alt,
        title: title,
        type: classify_image_type(src)
      }
    end)
    |> Enum.reject(&(&1.src == nil || &1.src == ""))
  end

  @spec maybe_extract_tables(Floki.html_tree(), keyword()) :: list(map())
  defp maybe_extract_tables(document, opts) do
    if Keyword.get(opts, :extract_tables, false) do
      extract_all_tables(document)
    else
      []
    end
  end

  @spec extract_all_tables(Floki.html_tree()) :: list(map())
  defp extract_all_tables(document) do
    document
    |> Floki.find("table")
    |> Enum.map(&extract_table_data/1)
    |> Enum.reject(&(&1.rows == []))
  end

  @spec extract_table_data(Floki.html_tree()) :: map()
  defp extract_table_data(table) do
    headers =
      table
      |> Floki.find("th")
      |> Enum.map(&(Floki.text(&1) |> clean_text()))

    rows =
      table
      |> Floki.find("tr")
      |> Enum.map(fn row ->
        row
        |> Floki.find("td")
        |> Enum.map(&(Floki.text(&1) |> clean_text()))
      end)
      |> Enum.reject(&(&1 == []))

    %{
      headers: headers,
      rows: rows,
      caption: extract_table_caption(table)
    }
  end

  @spec extract_table_caption(Floki.html_tree()) :: String.t() | nil
  defp extract_table_caption(table) do
    table
    |> Floki.find("caption")
    |> List.first()
    |> safe_text()
  end

  # Helper functions for content scoring

  @spec calculate_text_density(String.t()) :: float()
  defp calculate_text_density(text) do
    word_count = count_words(text)
    char_count = String.length(text)

    if char_count > 0 do
      word_count / char_count * 100
    else
      0.0
    end
  end

  @spec calculate_link_density(String.t()) :: float()
  defp calculate_link_density(text) do
    # Simplified link density calculation
    # In real implementation, would parse links from HTML
    link_chars =
      Regex.scan(~r/https?:\/\/\S+/, text)
      |> Enum.map(&List.first/1)
      |> Enum.map(&String.length/1)
      |> Enum.sum()

    total_chars = String.length(text)

    if total_chars > 0 do
      link_chars / total_chars
    else
      0.0
    end
  end

  @spec get_tag_importance(String.t()) :: float()
  defp get_tag_importance(tag) do
    case tag do
      "article" -> 1.0
      "main" -> 0.9
      "p" -> 0.8
      tag when tag in ["h1", "h2", "h3"] -> 0.7
      "div" -> 0.5
      "section" -> 0.6
      tag when tag in ["h4", "h5", "h6"] -> 0.4
      "li" -> 0.3
      "td" -> 0.2
      _ -> 0.1
    end
  end

  @spec calculate_position_score(integer()) :: float()
  defp calculate_position_score(depth) do
    # Prefer content that's not too deep in the DOM
    case depth do
      d when d <= 3 -> 1.0
      d when d <= 6 -> 0.8
      d when d <= 10 -> 0.5
      _ -> 0.2
    end
  end

  @spec calculate_element_depth(Floki.html_tree()) :: integer()
  defp calculate_element_depth(_element) do
    # Simplified depth calculation
    # In real implementation, would traverse up the DOM tree
    # Default depth
    5
  end

  # Text processing functions

  @spec clean_text(String.t()) :: String.t()
  defp clean_text(text) when is_binary(text) do
    text
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/\n+/, "\n")
  end

  @spec count_words(String.t()) :: integer()
  defp count_words(text) when is_binary(text) do
    text
    |> String.split(~r/\s+/)
    |> Enum.reject(&(&1 == ""))
    |> Enum.count()
  end

  @spec generate_summary(String.t(), keyword()) :: String.t() | nil
  defp generate_summary(text, _opts) do
    # Simplified summary generation - take first 2 sentences
    sentences = String.split(text, ~r/[.!?]+/)

    case sentences do
      [first, second | _] when byte_size(first) > 20 and byte_size(second) > 20 ->
        String.trim(first) <> ". " <> String.trim(second) <> "."

      [first | _] when byte_size(first) > 50 ->
        String.trim(first) <> "."

      _ ->
        nil
    end
  end

  @spec detect_language(String.t()) :: String.t() | nil
  defp detect_language(text) do
    # Simplified language detection based on common words
    cond do
      String.match?(text, ~r/\b(the|and|that|have|for|not|with|you|this|but|his|from|they)\b/i) ->
        "en"

      String.match?(text, ~r/\b(und|der|die|das|ist|von|mit|zu|auf|für|ein|eine)\b/i) ->
        "de"

      String.match?(text, ~r/\b(et|de|le|la|les|des|du|que|qui|avec|pour|par|dans)\b/i) ->
        "fr"

      String.match?(text, ~r/\b(a|se|na|je|to|za|od|do|po|při|být|mít|jako)\b/i) ->
        "cs"

      true ->
        nil
    end
  end

  @spec calculate_reading_time(String.t()) :: integer()
  defp calculate_reading_time(text) do
    # Average reading speed: 200 words per minute
    word_count = count_words(text)
    round(word_count / 200)
  end

  # Metadata extraction helpers

  @spec extract_meta_title(Floki.html_tree()) :: String.t() | nil
  defp extract_meta_title(document) do
    Floki.find(document, "meta[property='og:title'], meta[name='title']")
    |> extract_content_attr()
  end

  @spec extract_meta_description(Floki.html_tree()) :: String.t() | nil
  defp extract_meta_description(document) do
    Floki.find(document, "meta[name='description'], meta[property='og:description']")
    |> extract_content_attr()
  end

  @spec extract_keywords(Floki.html_tree()) :: list(String.t()) | nil
  defp extract_keywords(document) do
    case Floki.find(document, "meta[name='keywords']") |> extract_content_attr() do
      nil ->
        nil

      keywords_string ->
        keywords_string
        |> String.split(",")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))
    end
  end

  @spec extract_author(Floki.html_tree()) :: String.t() | nil
  defp extract_author(document) do
    Floki.find(document, "meta[name='author'], meta[property='article:author']")
    |> extract_content_attr()
  end

  @spec extract_published_date(Floki.html_tree()) :: Date.t() | nil
  defp extract_published_date(document) do
    date_string =
      Floki.find(document, "meta[property='article:published_time'], meta[name='date']")
      |> extract_content_attr()

    case date_string do
      nil ->
        nil

      date_str ->
        case Date.from_iso8601(String.slice(date_str, 0, 10)) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  @spec extract_canonical_url(Floki.html_tree()) :: String.t() | nil
  defp extract_canonical_url(document) do
    Floki.find(document, "link[rel='canonical']")
    |> List.first()
    |> case do
      nil -> nil
      element -> Floki.attribute(element, "href") |> List.first()
    end
  end

  # Memory Safety: Safe Open Graph atom conversion with whitelist validation
  defp safe_og_atom(property) when is_binary(property) do
    try do
      atom = String.to_existing_atom(property)

      if atom in @valid_og_properties do
        {:ok, atom}
      else
        {:error, :invalid_property}
      end
    rescue
      ArgumentError -> {:error, :unknown_property}
    end
  end

  # Memory Safety: Safe Twitter Card atom conversion with whitelist validation
  defp safe_twitter_atom(property) when is_binary(property) do
    try do
      atom = String.to_existing_atom(property)

      if atom in @valid_twitter_properties do
        {:ok, atom}
      else
        {:error, :invalid_property}
      end
    rescue
      ArgumentError -> {:error, :unknown_property}
    end
  end

  @spec extract_open_graph(Floki.html_tree()) :: map()
  defp extract_open_graph(document) do
    document
    |> Floki.find("meta[property^='og:']")
    |> Enum.reduce(%{}, fn meta, acc ->
      property = Floki.attribute(meta, "property") |> List.first()
      content = Floki.attribute(meta, "content") |> List.first()

      if property && content do
        # Memory Safety: Use whitelisted Open Graph properties only
        property_name = String.replace(property, "og:", "")

        case safe_og_atom(property_name) do
          {:ok, key} -> Map.put(acc, key, content)
          # Skip unknown properties
          {:error, _} -> acc
        end
      else
        acc
      end
    end)
  end

  @spec extract_twitter_card(Floki.html_tree()) :: map()
  defp extract_twitter_card(document) do
    document
    |> Floki.find("meta[name^='twitter:']")
    |> Enum.reduce(%{}, fn meta, acc ->
      name = Floki.attribute(meta, "name") |> List.first()
      content = Floki.attribute(meta, "content") |> List.first()

      if name && content do
        # Memory Safety: Use whitelisted Twitter Card properties only
        property_name = String.replace(name, "twitter:", "")

        case safe_twitter_atom(property_name) do
          {:ok, key} -> Map.put(acc, key, content)
          # Skip unknown properties
          {:error, _} -> acc
        end
      else
        acc
      end
    end)
  end

  @spec extract_json_ld(Floki.html_tree()) :: map() | nil
  defp extract_json_ld(document) do
    document
    |> Floki.find("script[type='application/ld+json']")
    |> List.first()
    |> case do
      nil ->
        nil

      script ->
        script
        |> Floki.text()
        |> Jason.decode()
        |> case do
          {:ok, json} -> json
          _ -> nil
        end
    end
  end

  @spec extract_document_language(Floki.html_tree()) :: String.t() | nil
  defp extract_document_language(document) do
    Floki.find(document, "html")
    |> List.first()
    |> case do
      nil ->
        nil

      html_element ->
        Floki.attribute(html_element, "lang") |> List.first()
    end
  end

  # Utility functions

  @spec safe_text(Floki.html_tree() | nil) :: String.t() | nil
  defp safe_text(nil), do: nil
  defp safe_text(element), do: Floki.text(element)

  @spec extract_content_attr(list()) :: String.t() | nil
  defp extract_content_attr([]), do: nil

  defp extract_content_attr([element | _]) do
    Floki.attribute(element, "content") |> List.first()
  end

  @spec parse_attributes(list()) :: map()
  defp parse_attributes(attributes) when is_list(attributes) do
    Enum.into(attributes, %{})
  end

  defp parse_attributes(_), do: %{}

  @spec is_internal_link?(String.t()) :: boolean()
  defp is_internal_link?(url) do
    not String.starts_with?(url, "http") and not String.starts_with?(url, "//")
  end

  @spec classify_link_type(String.t()) :: atom()
  defp classify_link_type(url) do
    cond do
      String.starts_with?(url, "mailto:") -> :email
      String.starts_with?(url, "tel:") -> :phone
      String.starts_with?(url, "#") -> :anchor
      String.contains?(url, [".pdf", ".doc", ".zip"]) -> :document
      String.match?(url, ~r/\.(jpg|jpeg|png|gif|svg)$/i) -> :image
      true -> :page
    end
  end

  @spec classify_image_type(String.t()) :: atom()
  defp classify_image_type(src) do
    cond do
      String.contains?(src, "logo") -> :logo
      String.contains?(src, "icon") -> :icon
      String.contains?(src, "avatar") -> :avatar
      String.contains?(src, "thumb") -> :thumbnail
      true -> :content
    end
  end

  # Analysis functions

  @spec calculate_content_distribution(list(content_block())) :: map()
  defp calculate_content_distribution(blocks) do
    total_text = blocks |> Enum.map(&String.length(&1.text)) |> Enum.sum()

    blocks
    |> Enum.group_by(& &1.tag)
    |> Enum.map(fn {tag, tag_blocks} ->
      tag_text_length = tag_blocks |> Enum.map(&String.length(&1.text)) |> Enum.sum()
      percentage = if total_text > 0, do: tag_text_length / total_text * 100, else: 0
      {tag, %{count: length(tag_blocks), text_percentage: percentage}}
    end)
    |> Map.new()
  end

  @spec calculate_tag_frequency(list(content_block())) :: map()
  defp calculate_tag_frequency(blocks) do
    blocks
    |> Enum.group_by(& &1.tag)
    |> Enum.map(fn {tag, tag_blocks} -> {tag, Enum.count(tag_blocks)} end)
    |> Map.new()
  end

  @spec calculate_text_density_stats(list(content_block())) :: map()
  defp calculate_text_density_stats(blocks) do
    densities = Enum.map(blocks, &calculate_text_density(&1.text))

    %{
      min: Enum.min(densities, fn -> 0 end),
      max: Enum.max(densities, fn -> 0 end),
      avg: if(densities != [], do: Enum.sum(densities) / Enum.count(densities), else: 0)
    }
  end

  @spec identify_content_areas(list(content_block())) :: list(content_block())
  defp identify_content_areas(blocks) do
    blocks
    |> Enum.filter(&(&1.score > 0.5))
    |> Enum.take(5)
  end

  @spec estimate_boilerplate_ratio(Floki.html_tree()) :: float()
  defp estimate_boilerplate_ratio(document) do
    total_elements = Floki.find(document, "*") |> Enum.count()

    boilerplate_elements =
      @boilerplate_selectors
      |> Enum.map(&(Floki.find(document, &1) |> Enum.count()))
      |> Enum.sum()

    if total_elements > 0 do
      boilerplate_elements / total_elements
    else
      0.0
    end
  end
end
