defmodule Prismatic.AutoCrawler.Parser do
  @moduledoc """
  AutoCrawler Parser - Structural HTML analysis and feature extraction.

  Implements robust HTML parsing with:
  - Floki-based structural analysis (no brittle CSS selectors)
  - Versioned feature vector extraction for ML compatibility
  - DOM structural features (element counts, nesting, attributes)
  - Text features (content analysis, language detection, ratios)
  - Response features (size, encoding, headers, timing)
  - Deterministic feature computation for consistent ML training

  ## Feature Vector Schema

  The parser produces versioned feature vectors with three main categories:

      %{
        version: "1.0.0",
        url: "https://example.com",
        timestamp: ~U[2025-12-14 12:00:00Z],
        features: %{
          dom_structural: %{...},     # Element counts, nesting, structure
          text_content: %{...},       # Text analysis, language, content ratios
          response_meta: %{...}       # Response size, headers, timing
        },
        raw_data: %{...}             # Preserved for rule induction
      }

  ## Usage

      # Parse HTML response
      {:ok, feature_vector} = Parser.parse_response(response, url)

      # Extract specific feature categories
      dom_features = Parser.extract_dom_features(document)
      text_features = Parser.extract_text_features(document, text_content)

      # Validate feature schema
      :ok = Parser.validate_features(feature_vector)

  ## Configuration

      config :prismatic, Prismatic.AutoCrawler.Parser,
        feature_version: "1.0.0",
        max_text_length: 100_000,
        max_links_analyzed: 500,
        dom_analysis_depth: 10,
        preserve_raw_data: true

  """

  require Logger

  @typedoc "Feature vector version"
  @type version :: String.t()

  @typedoc "DOM structural features"
  @type dom_features :: %{
          element_count: non_neg_integer(),
          unique_tag_count: non_neg_integer(),
          max_nesting_depth: non_neg_integer(),
          avg_nesting_depth: float(),
          text_to_html_ratio: float(),
          link_count: non_neg_integer(),
          form_count: non_neg_integer(),
          image_count: non_neg_integer(),
          table_count: non_neg_integer(),
          list_count: non_neg_integer(),
          heading_count: non_neg_integer(),
          script_count: non_neg_integer(),
          style_count: non_neg_integer(),
          meta_count: non_neg_integer(),
          attribute_diversity: float(),
          id_attribute_count: non_neg_integer(),
          class_attribute_count: non_neg_integer(),
          custom_attributes: non_neg_integer()
        }

  @typedoc "Text content features"
  @type text_features :: %{
          total_text_length: non_neg_integer(),
          word_count: non_neg_integer(),
          sentence_count: non_neg_integer(),
          paragraph_count: non_neg_integer(),
          avg_word_length: float(),
          avg_sentence_length: float(),
          punctuation_ratio: float(),
          uppercase_ratio: float(),
          digit_ratio: float(),
          special_char_ratio: float(),
          language_detected: String.t() | nil,
          content_categories: [String.t()],
          readability_score: float(),
          duplicate_text_ratio: float(),
          boilerplate_ratio: float()
        }

  @typedoc "Response metadata features"
  @type response_features :: %{
          status_code: pos_integer(),
          content_length: non_neg_integer(),
          content_type: String.t(),
          charset: String.t() | nil,
          response_time_ms: pos_integer(),
          redirect_count: non_neg_integer(),
          compression_ratio: float(),
          header_count: non_neg_integer(),
          cache_directives: [String.t()],
          security_headers: [String.t()],
          server_technology: String.t() | nil
        }

  @typedoc "Complete feature vector"
  @type feature_vector :: %{
          version: version(),
          url: String.t(),
          timestamp: DateTime.t(),
          features: %{
            dom_structural: dom_features(),
            text_content: text_features(),
            response_meta: response_features()
          },
          raw_data: map()
        }

  # Current feature schema version
  @feature_version "1.0.0"

  # Configuration defaults
  @default_config %{
    feature_version: @feature_version,
    max_text_length: 100_000,
    max_links_analyzed: 500,
    dom_analysis_depth: 10,
    preserve_raw_data: true
  }

  # Content categories for classification
  @content_categories [
    "navigation",
    "content",
    "sidebar",
    "footer",
    "header",
    "advertisement",
    "form",
    "media",
    "social",
    "legal"
  ]

  ## Public API

  @doc """
  Parse HTML response and extract complete feature vector.

  ## Parameters

    * `response` - HTTP response with body, headers, and metadata
    * `url` - Original URL for context
    * `opts` - Optional configuration overrides

  Returns `{:ok, feature_vector}` on success, `{:error, reason}` on failure.
  """
  @spec parse_response(map(), String.t(), keyword()) ::
          {:ok, feature_vector()} | {:error, atom()}
  def parse_response(response, url, opts \\ []) do
    config = Map.merge(@default_config, Map.new(opts))

    with {:ok, document} <- parse_html_document(response.body),
         {:ok, text_content} <- extract_text_content(document, config),
         {:ok, dom_features} <- extract_dom_features(document, config),
         {:ok, text_features} <- extract_text_features(text_content, config),
         {:ok, response_features} <- extract_response_features(response, config) do
      feature_vector = %{
        version: config.feature_version,
        url: url,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        features: %{
          dom_structural: dom_features,
          text_content: text_features,
          response_meta: response_features
        },
        raw_data: build_raw_data(document, response, config)
      }

      {:ok, feature_vector}
    else
      {:error, reason} = error ->
        Logger.warning("Failed to parse response for #{url}: #{reason}")
        error
    end
  end

  @doc """
  Extract DOM structural features from parsed HTML document.
  """
  @spec extract_dom_features(Floki.html_tree(), map()) :: {:ok, dom_features()} | {:error, atom()}
  def extract_dom_features(document, _config \\ @default_config) do
    try do
      features = %{
        element_count: count_elements(document),
        unique_tag_count: count_unique_tags(document),
        max_nesting_depth: calculate_max_nesting_depth(document),
        avg_nesting_depth: calculate_avg_nesting_depth(document),
        text_to_html_ratio: calculate_text_ratio(document),
        link_count: count_links(document),
        form_count: count_forms(document),
        image_count: count_images(document),
        table_count: count_tables(document),
        list_count: count_lists(document),
        heading_count: count_headings(document),
        script_count: count_scripts(document),
        style_count: count_styles(document),
        meta_count: count_meta_tags(document),
        attribute_diversity: calculate_attribute_diversity(document),
        id_attribute_count: count_id_attributes(document),
        class_attribute_count: count_class_attributes(document),
        custom_attributes: count_custom_attributes(document)
      }

      {:ok, features}
    rescue
      e ->
        Logger.error("Error extracting DOM features: #{inspect(e)}")
        {:error, :dom_extraction_failed}
    end
  end

  @doc """
  Extract text content features from document text.
  """
  @spec extract_text_features(String.t(), map()) :: {:ok, text_features()} | {:error, atom()}
  def extract_text_features(text_content, config \\ @default_config) do
    try do
      # Truncate text if too long
      truncated_text = String.slice(text_content, 0, config.max_text_length)

      features = %{
        total_text_length: String.length(truncated_text),
        word_count: count_words(truncated_text),
        sentence_count: count_sentences(truncated_text),
        paragraph_count: count_paragraphs(truncated_text),
        avg_word_length: calculate_avg_word_length(truncated_text),
        avg_sentence_length: calculate_avg_sentence_length(truncated_text),
        punctuation_ratio: calculate_punctuation_ratio(truncated_text),
        uppercase_ratio: calculate_uppercase_ratio(truncated_text),
        digit_ratio: calculate_digit_ratio(truncated_text),
        special_char_ratio: calculate_special_char_ratio(truncated_text),
        language_detected: detect_language(truncated_text),
        content_categories: classify_content_categories(truncated_text),
        readability_score: calculate_readability_score(truncated_text),
        duplicate_text_ratio: calculate_duplicate_ratio(truncated_text),
        boilerplate_ratio: calculate_boilerplate_ratio(truncated_text)
      }

      {:ok, features}
    rescue
      e ->
        Logger.error("Error extracting text features: #{inspect(e)}")
        {:error, :text_extraction_failed}
    end
  end

  @doc """
  Extract response metadata features.
  """
  @spec extract_response_features(map(), map()) :: {:ok, response_features()} | {:error, atom()}
  def extract_response_features(response, _config \\ @default_config) do
    try do
      headers = Map.get(response, :headers, [])

      features = %{
        status_code: response.status,
        content_length: byte_size(response.body),
        content_type: get_header_value(headers, "content-type", "text/html"),
        charset: extract_charset(headers),
        response_time_ms: Map.get(response, :duration_ms, 0),
        redirect_count: Map.get(response, :redirect_count, 0),
        compression_ratio: calculate_compression_ratio(response),
        header_count: length(headers),
        cache_directives: extract_cache_directives(headers),
        security_headers: extract_security_headers(headers),
        server_technology: detect_server_technology(headers)
      }

      {:ok, features}
    rescue
      e ->
        Logger.error("Error extracting response features: #{inspect(e)}")
        {:error, :response_extraction_failed}
    end
  end

  @doc """
  Validate feature vector schema and completeness.
  """
  @spec validate_features(feature_vector()) :: :ok | {:error, [String.t()]}
  def validate_features(feature_vector) do
    errors = []

    errors =
      if not is_binary(feature_vector.version), do: ["Invalid version" | errors], else: errors

    errors = if not is_binary(feature_vector.url), do: ["Invalid URL" | errors], else: errors

    errors =
      if not match?(%DateTime{}, feature_vector.timestamp),
        do: ["Invalid timestamp" | errors],
        else: errors

    # Validate feature categories
    features = feature_vector.features

    errors =
      if not is_map(features.dom_structural), do: ["Missing DOM features" | errors], else: errors

    errors =
      if not is_map(features.text_content), do: ["Missing text features" | errors], else: errors

    errors =
      if not is_map(features.response_meta),
        do: ["Missing response features" | errors],
        else: errors

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  ## Private Functions - HTML Parsing

  @spec parse_html_document(String.t()) :: {:ok, Floki.html_tree()} | {:error, atom()}
  defp parse_html_document(html_body) when is_binary(html_body) do
    case Floki.parse_document(html_body) do
      {:ok, document} -> {:ok, document}
      {:error, _reason} -> {:error, :invalid_html}
    end
  end

  @spec extract_text_content(Floki.html_tree(), map()) :: {:ok, String.t()} | {:error, atom()}
  defp extract_text_content(document, _config) do
    try do
      # Extract visible text content, excluding script and style tags
      text_content =
        document
        |> Floki.find("body")
        |> Floki.filter_out("script, style, noscript")
        |> Floki.text()
        |> String.trim()

      {:ok, text_content}
    rescue
      _ -> {:error, :text_extraction_failed}
    end
  end

  ## Private Functions - DOM Feature Extraction

  @spec count_elements(Floki.html_tree()) :: non_neg_integer()
  defp count_elements(document) do
    Floki.traverse_and_update(document, 0, fn
      {_tag, _attrs, _children}, acc -> {nil, acc + 1}
      _text, acc -> {nil, acc}
    end)
    |> elem(1)
  end

  @spec count_unique_tags(Floki.html_tree()) :: non_neg_integer()
  defp count_unique_tags(document) do
    document
    |> Floki.traverse_and_update(MapSet.new(), fn
      {tag, _attrs, _children}, acc -> {nil, MapSet.put(acc, tag)}
      _text, acc -> {nil, acc}
    end)
    |> elem(1)
    |> MapSet.size()
  end

  @spec calculate_max_nesting_depth(Floki.html_tree()) :: non_neg_integer()
  defp calculate_max_nesting_depth(document) do
    calculate_depth(document, 0, 0)
  end

  @spec calculate_depth(Floki.html_tree(), non_neg_integer(), non_neg_integer()) ::
          non_neg_integer()
  defp calculate_depth([], _current_depth, max_depth), do: max_depth

  defp calculate_depth([{_tag, _attrs, children} | siblings], current_depth, max_depth) do
    child_max = calculate_depth(children, current_depth + 1, max_depth)
    sibling_max = calculate_depth(siblings, current_depth, max_depth)
    max(child_max, sibling_max)
  end

  defp calculate_depth([_text | siblings], current_depth, max_depth) do
    calculate_depth(siblings, current_depth, max_depth)
  end

  @spec calculate_avg_nesting_depth(Floki.html_tree()) :: float()
  defp calculate_avg_nesting_depth(document) do
    {total_depth, element_count} = calculate_total_depth(document, 0, {0, 0})

    case element_count do
      0 -> 0.0
      _ -> total_depth / element_count
    end
  end

  @spec calculate_total_depth(
          Floki.html_tree(),
          non_neg_integer(),
          {non_neg_integer(), non_neg_integer()}
        ) ::
          {non_neg_integer(), non_neg_integer()}
  defp calculate_total_depth([], _depth, acc), do: acc

  defp calculate_total_depth([{_tag, _attrs, children} | siblings], depth, {total, count}) do
    {child_total, child_count} =
      calculate_total_depth(children, depth + 1, {total + depth, count + 1})

    calculate_total_depth(siblings, depth, {child_total, child_count})
  end

  defp calculate_total_depth([_text | siblings], depth, acc) do
    calculate_total_depth(siblings, depth, acc)
  end

  @spec calculate_text_ratio(Floki.html_tree()) :: float()
  defp calculate_text_ratio(document) do
    html_size = document |> Floki.raw_html() |> String.length()
    text_size = document |> Floki.text() |> String.length()

    case html_size do
      0 -> 0.0
      _ -> text_size / html_size
    end
  end

  @spec count_links(Floki.html_tree()) :: non_neg_integer()
  defp count_links(document) do
    document |> Floki.find("a[href]") |> Enum.count()
  end

  @spec count_forms(Floki.html_tree()) :: non_neg_integer()
  defp count_forms(document) do
    document |> Floki.find("form") |> Enum.count()
  end

  @spec count_images(Floki.html_tree()) :: non_neg_integer()
  defp count_images(document) do
    document |> Floki.find("img") |> Enum.count()
  end

  @spec count_tables(Floki.html_tree()) :: non_neg_integer()
  defp count_tables(document) do
    document |> Floki.find("table") |> Enum.count()
  end

  @spec count_lists(Floki.html_tree()) :: non_neg_integer()
  defp count_lists(document) do
    ul_count = document |> Floki.find("ul") |> Enum.count()
    ol_count = document |> Floki.find("ol") |> Enum.count()
    ul_count + ol_count
  end

  @spec count_headings(Floki.html_tree()) :: non_neg_integer()
  defp count_headings(document) do
    document |> Floki.find("h1, h2, h3, h4, h5, h6") |> Enum.count()
  end

  @spec count_scripts(Floki.html_tree()) :: non_neg_integer()
  defp count_scripts(document) do
    document |> Floki.find("script") |> Enum.count()
  end

  @spec count_styles(Floki.html_tree()) :: non_neg_integer()
  defp count_styles(document) do
    document |> Floki.find("style, link[rel='stylesheet']") |> Enum.count()
  end

  @spec count_meta_tags(Floki.html_tree()) :: non_neg_integer()
  defp count_meta_tags(document) do
    document |> Floki.find("meta") |> Enum.count()
  end

  @spec calculate_attribute_diversity(Floki.html_tree()) :: float()
  defp calculate_attribute_diversity(document) do
    {unique_attrs, total_attrs} =
      document
      |> Floki.traverse_and_update({MapSet.new(), 0}, fn
        {_tag, attrs, _children}, {unique_set, total} ->
          attr_names = Enum.map(attrs, fn {name, _value} -> name end)
          new_unique = Enum.reduce(attr_names, unique_set, &MapSet.put(&2, &1))
          {nil, {new_unique, total + Enum.count(attr_names)}}

        _text, acc ->
          {nil, acc}
      end)
      |> elem(1)

    case total_attrs do
      0 -> 0.0
      _ -> MapSet.size(unique_attrs) / total_attrs
    end
  end

  @spec count_id_attributes(Floki.html_tree()) :: non_neg_integer()
  defp count_id_attributes(document) do
    document |> Floki.find("[id]") |> Enum.count()
  end

  @spec count_class_attributes(Floki.html_tree()) :: non_neg_integer()
  defp count_class_attributes(document) do
    document |> Floki.find("[class]") |> Enum.count()
  end

  @spec count_custom_attributes(Floki.html_tree()) :: non_neg_integer()
  defp count_custom_attributes(document) do
    standard_attrs = MapSet.new(~w[
      id class style src href alt title type value name action method
      width height target rel charset content lang dir hidden disabled
      checked selected multiple readonly required placeholder autocomplete
      data- aria-
    ])

    document
    |> Floki.traverse_and_update(0, fn
      {_tag, attrs, _children}, acc ->
        custom_count =
          Enum.count(attrs, fn {name, _value} ->
            not MapSet.member?(standard_attrs, name) and
              not String.starts_with?(name, "data-") and
              not String.starts_with?(name, "aria-")
          end)

        {nil, acc + custom_count}

      _text, acc ->
        {nil, acc}
    end)
    |> elem(1)
  end

  ## Private Functions - Text Feature Extraction

  @spec count_words(String.t()) :: non_neg_integer()
  defp count_words(text) do
    text
    |> String.split()
    |> Enum.count()
  end

  @spec count_sentences(String.t()) :: non_neg_integer()
  defp count_sentences(text) do
    text
    |> String.split(~r/[.!?]+/)
    |> Enum.filter(&(String.trim(&1) != ""))
    |> Enum.count()
  end

  @spec count_paragraphs(String.t()) :: non_neg_integer()
  defp count_paragraphs(text) do
    text
    |> String.split(~r/\n\s*\n/)
    |> Enum.filter(&(String.trim(&1) != ""))
    |> Enum.count()
  end

  @spec calculate_avg_word_length(String.t()) :: float()
  defp calculate_avg_word_length(text) do
    words = String.split(text)

    case Enum.count(words) do
      0 ->
        0.0

      count ->
        total_length = words |> Enum.map(&String.length/1) |> Enum.sum()
        total_length / count
    end
  end

  @spec calculate_avg_sentence_length(String.t()) :: float()
  defp calculate_avg_sentence_length(text) do
    sentences = String.split(text, ~r/[.!?]+/) |> Enum.filter(&(String.trim(&1) != ""))

    case Enum.count(sentences) do
      0 ->
        0.0

      count ->
        total_words = sentences |> Enum.map(&count_words/1) |> Enum.sum()
        total_words / count
    end
  end

  @spec calculate_punctuation_ratio(String.t()) :: float()
  defp calculate_punctuation_ratio(text) do
    punctuation_count = text |> String.replace(~r/[^\p{P}]/, "") |> String.length()
    total_length = String.length(text)

    case total_length do
      0 -> 0.0
      _ -> punctuation_count / total_length
    end
  end

  @spec calculate_uppercase_ratio(String.t()) :: float()
  defp calculate_uppercase_ratio(text) do
    uppercase_count = text |> String.replace(~r/[^A-Z]/, "") |> String.length()
    total_letters = text |> String.replace(~r/[^A-Za-z]/, "") |> String.length()

    case total_letters do
      0 -> 0.0
      _ -> uppercase_count / total_letters
    end
  end

  @spec calculate_digit_ratio(String.t()) :: float()
  defp calculate_digit_ratio(text) do
    digit_count = text |> String.replace(~r/[^0-9]/, "") |> String.length()
    total_length = String.length(text)

    case total_length do
      0 -> 0.0
      _ -> digit_count / total_length
    end
  end

  @spec calculate_special_char_ratio(String.t()) :: float()
  defp calculate_special_char_ratio(text) do
    special_count = text |> String.replace(~r/[A-Za-z0-9\s\p{P}]/, "") |> String.length()
    total_length = String.length(text)

    case total_length do
      0 -> 0.0
      _ -> special_count / total_length
    end
  end

  @spec detect_language(String.t()) :: String.t() | nil
  defp detect_language(text) do
    # Simple language detection based on common words
    # This could be enhanced with a proper language detection library
    word_sample = text |> String.downcase() |> String.split() |> Enum.take(50)

    english_indicators = ~w[the and or but in on at to for of with]
    czech_indicators = ~w[je a to se na za od do při]
    german_indicators = ~w[der die das und oder aber in auf an zu für]

    english_score = Enum.count(word_sample, &Enum.member?(english_indicators, &1))
    czech_score = Enum.count(word_sample, &Enum.member?(czech_indicators, &1))
    german_score = Enum.count(word_sample, &Enum.member?(german_indicators, &1))

    max_score = max(english_score, max(czech_score, german_score))

    cond do
      max_score == 0 -> nil
      english_score == max_score -> "en"
      czech_score == max_score -> "cs"
      german_score == max_score -> "de"
      true -> "unknown"
    end
  end

  @spec classify_content_categories(String.t()) :: [String.t()]
  defp classify_content_categories(text) do
    text_lower = String.downcase(text)

    @content_categories
    |> Enum.filter(fn category ->
      case category do
        "navigation" -> String.contains?(text_lower, ~w[menu nav home about contact])
        "content" -> String.contains?(text_lower, ~w[article content main body text])
        "sidebar" -> String.contains?(text_lower, ~w[sidebar aside widget])
        "footer" -> String.contains?(text_lower, ~w[footer copyright terms privacy])
        "header" -> String.contains?(text_lower, ~w[header banner logo title])
        "advertisement" -> String.contains?(text_lower, ~w[ad advertisement banner promo])
        "form" -> String.contains?(text_lower, ~w[form input submit login register])
        "media" -> String.contains?(text_lower, ~w[image video audio gallery media])
        "social" -> String.contains?(text_lower, ~w[share facebook twitter social follow])
        "legal" -> String.contains?(text_lower, ~w[terms conditions privacy policy legal])
        _ -> false
      end
    end)
  end

  @spec calculate_readability_score(String.t()) :: float()
  defp calculate_readability_score(text) do
    # Simple readability metric (Flesch-like)
    word_count = count_words(text)
    sentence_count = count_sentences(text)

    if sentence_count > 0 and word_count > 0 do
      avg_sentence_length = word_count / sentence_count
      # Simplified score: shorter sentences = higher readability
      max(0.0, 100.0 - avg_sentence_length * 2.0)
    else
      0.0
    end
  end

  @spec calculate_duplicate_ratio(String.t()) :: float()
  defp calculate_duplicate_ratio(text) do
    words = String.split(text)
    unique_words = words |> Enum.uniq() |> Enum.count()
    total_words = Enum.count(words)

    case total_words do
      0 -> 0.0
      _ -> 1.0 - unique_words / total_words
    end
  end

  @spec calculate_boilerplate_ratio(String.t()) :: float()
  defp calculate_boilerplate_ratio(text) do
    # Estimate boilerplate based on common boilerplate phrases
    boilerplate_phrases = ~w[
      "copyright" "all rights reserved" "privacy policy" "terms of service"
      "cookies" "click here" "read more" "contact us" "subscribe"
    ]

    boilerplate_count =
      boilerplate_phrases
      |> Enum.map(&String.contains?(String.downcase(text), &1))
      |> Enum.count(& &1)

    # Rough approximation
    min(1.0, boilerplate_count / 5.0)
  end

  ## Private Functions - Response Feature Extraction

  @spec extract_charset([{String.t(), String.t()}]) :: String.t() | nil
  defp extract_charset(headers) do
    case get_header_value(headers, "content-type") do
      nil ->
        nil

      content_type ->
        case Regex.run(~r/charset=([^;\s]+)/i, content_type) do
          [_, charset] -> String.downcase(charset)
          nil -> nil
        end
    end
  end

  @spec calculate_compression_ratio(map()) :: float()
  defp calculate_compression_ratio(response) do
    # Estimate compression by checking content-encoding header
    headers = Map.get(response, :headers, [])
    content_encoding = get_header_value(headers, "content-encoding")

    case content_encoding do
      nil ->
        1.0

      encoding when encoding in ["gzip", "deflate", "br"] ->
        # Rough estimates for common compression algorithms
        case encoding do
          "gzip" -> 0.7
          "deflate" -> 0.75
          "br" -> 0.65
          _ -> 0.8
        end

      _ ->
        1.0
    end
  end

  @spec extract_cache_directives([{String.t(), String.t()}]) :: [String.t()]
  defp extract_cache_directives(headers) do
    cache_control = get_header_value(headers, "cache-control", "")

    cache_control
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 != ""))
  end

  @spec extract_security_headers([{String.t(), String.t()}]) :: [String.t()]
  defp extract_security_headers(headers) do
    security_header_names = [
      "strict-transport-security",
      "content-security-policy",
      "x-frame-options",
      "x-content-type-options",
      "x-xss-protection",
      "referrer-policy"
    ]

    headers
    |> Enum.filter(fn {name, _value} ->
      String.downcase(name) in security_header_names
    end)
    |> Enum.map(fn {name, _value} -> String.downcase(name) end)
  end

  @spec detect_server_technology([{String.t(), String.t()}]) :: String.t() | nil
  defp detect_server_technology(headers) do
    server_header = get_header_value(headers, "server")
    x_powered_by = get_header_value(headers, "x-powered-by")

    cond do
      server_header -> String.split(server_header, "/") |> hd()
      x_powered_by -> String.split(x_powered_by, "/") |> hd()
      true -> nil
    end
  end

  @spec get_header_value([{String.t(), String.t()}], String.t(), String.t() | nil) ::
          String.t() | nil
  defp get_header_value(headers, header_name, default \\ nil) do
    case Enum.find(headers, fn {name, _value} ->
           String.downcase(name) == String.downcase(header_name)
         end) do
      {_name, value} -> value
      nil -> default
    end
  end

  @spec build_raw_data(Floki.html_tree(), map(), map()) :: map()
  defp build_raw_data(document, response, config) do
    if config.preserve_raw_data do
      %{
        html_sample: document |> Floki.raw_html() |> String.slice(0, 1000),
        headers: Map.get(response, :headers, []),
        response_metadata: %{
          status: response.status,
          content_length: byte_size(response.body),
          duration_ms: Map.get(response, :duration_ms, 0)
        }
      }
    else
      %{}
    end
  end
end
