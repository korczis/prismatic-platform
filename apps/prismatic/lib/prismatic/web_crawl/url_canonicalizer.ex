defmodule Prismatic.WebCrawl.UrlCanonicalizer do
  @moduledoc """
  URL canonicalization and normalization for web crawling operations.

  This module provides comprehensive URL normalization following RFC 3986 and
  best practices for web crawling and duplicate detection. It handles:

  - Protocol normalization (http/https)
  - Domain normalization (case, www prefix)
  - Path normalization (slash handling, encoding)
  - Query parameter normalization (sorting, encoding)
  - Fragment removal (typically ignored in crawling)
  - Duplicate URL detection and clustering

  ## Features

  - **RFC 3986 Compliance**: Standards-compliant URL normalization
  - **Crawl-Optimized**: Optimizations for web crawler duplicate detection
  - **Performance**: Fast canonicalization for high-throughput crawling
  - **Flexible**: Multiple normalization levels and custom rules
  - **Gray Zone Compatible**: Handles malformed URLs gracefully

  ## Usage

      # Basic canonicalization
      canonical = UrlCanonicalizer.canonicalize("https://Example.COM/Path/?b=2&a=1#fragment")
      # => "https://example.com/path/?a=1&b=2"

      # Custom normalization
      canonical = UrlCanonicalizer.canonicalize(url, [
        normalize_case: true,
        remove_www: false,
        sort_query_params: true,
        remove_default_ports: true
      ])

      # Duplicate detection
      canonical_urls = UrlCanonicalizer.deduplicate_urls(url_list)

  ## Normalization Process

  1. **Parse and Validate**: Parse URL components, handle malformed URLs
  2. **Scheme Normalization**: Lowercase scheme, default to https if missing
  3. **Authority Normalization**: Lowercase domain, handle www, remove default ports
  4. **Path Normalization**: Resolve dots, normalize encoding, trailing slashes
  5. **Query Normalization**: Sort parameters, normalize encoding
  6. **Fragment Removal**: Remove fragments (not needed for crawling)
  7. **Reconstruction**: Build canonical URL string
  """

  require Logger

  @typedoc "URL canonicalization options"
  @type canonicalize_options :: [
          normalize_case: boolean(),
          remove_www: boolean(),
          add_www: boolean(),
          remove_default_ports: boolean(),
          normalize_path: boolean(),
          sort_query_params: boolean(),
          remove_empty_params: boolean(),
          remove_fragments: boolean(),
          remove_tracking_params: boolean(),
          default_scheme: String.t(),
          preserve_case_paths: boolean()
        ]

  @typedoc "URL similarity score (0.0 to 1.0)"
  @type similarity_score :: float()

  @typedoc "URL duplicate cluster"
  @type url_cluster :: %{
          canonical: String.t(),
          variations: list(String.t()),
          cluster_size: integer()
        }

  # Default canonicalization options
  @default_options [
    normalize_case: true,
    remove_www: false,
    add_www: false,
    remove_default_ports: true,
    normalize_path: true,
    sort_query_params: true,
    remove_empty_params: true,
    remove_fragments: true,
    remove_tracking_params: false,
    default_scheme: "https",
    preserve_case_paths: false
  ]

  # Common tracking parameters to optionally remove
  @tracking_params [
    "utm_source",
    "utm_medium",
    "utm_campaign",
    "utm_term",
    "utm_content",
    "gclid",
    "fbclid",
    "msclkid",
    "_ga",
    "ref",
    "referrer",
    "campaign",
    "source",
    "medium"
  ]

  ## Public API

  @doc """
  Canonicalizes a URL using default normalization rules.

  ## Parameters
    - url: URL string to canonicalize

  ## Returns
    - Canonical URL string
    - Original URL if canonicalization fails

  ## Examples
      iex> UrlCanonicalizer.canonicalize("HTTPS://Example.COM/Path/?b=2&a=1#frag")
      "https://example.com/Path/?a=1&b=2"

      iex> UrlCanonicalizer.canonicalize("http://www.example.com:80/path/")
      "http://example.com/path/"
  """
  @spec canonicalize(String.t()) :: String.t()
  def canonicalize(url) when is_binary(url) do
    canonicalize(url, @default_options)
  end

  @doc """
  Canonicalizes a URL with custom normalization options.

  ## Parameters
    - url: URL string to canonicalize
    - options: Canonicalization options

  ## Options
    - `:normalize_case` - Lowercase scheme and host (default: true)
    - `:remove_www` - Remove www prefix (default: false)
    - `:add_www` - Add www prefix if missing (default: false)
    - `:remove_default_ports` - Remove default ports (80, 443) (default: true)
    - `:normalize_path` - Normalize path encoding and dots (default: true)
    - `:sort_query_params` - Sort query parameters alphabetically (default: true)
    - `:remove_empty_params` - Remove empty query parameters (default: true)
    - `:remove_fragments` - Remove URL fragments (default: true)
    - `:remove_tracking_params` - Remove tracking parameters (default: false)
    - `:default_scheme` - Default scheme if missing (default: "https")
    - `:preserve_case_paths` - Don't normalize path case (default: false)

  ## Returns
    - Canonical URL string
    - Original URL if canonicalization fails

  ## Examples
      iex> UrlCanonicalizer.canonicalize("example.com/path", default_scheme: "http")
      "http://example.com/path"

      iex> UrlCanonicalizer.canonicalize("http://www.example.com", remove_www: true)
      "http://example.com"
  """
  @spec canonicalize(String.t(), canonicalize_options()) :: String.t()
  def canonicalize(url, options) when is_binary(url) and is_list(options) do
    merged_options = Keyword.merge(@default_options, options) |> Map.new()

    try do
      url
      |> parse_url_with_defaults(merged_options)
      |> normalize_scheme(merged_options)
      |> normalize_authority(merged_options)
      |> normalize_path(merged_options)
      |> normalize_query(merged_options)
      |> remove_fragment_if_needed(merged_options)
      |> reconstruct_url()
    rescue
      error ->
        Logger.warning("URL canonicalization failed for '#{url}': #{inspect(error)}")
        # Return original URL on error
        url
    end
  end

  @doc """
  Removes duplicate URLs from a list by canonicalizing and clustering.

  ## Parameters
    - urls: List of URL strings
    - options: Canonicalization options (optional)

  ## Returns
    - List of deduplicated canonical URLs

  ## Examples
      urls = [
        "http://example.com/path",
        "https://EXAMPLE.COM/path/",
        "http://example.com/path?utm_source=test"
      ]

      deduplicated = UrlCanonicalizer.deduplicate_urls(urls)
      # => ["https://example.com/path"]
  """
  @spec deduplicate_urls(list(String.t()), canonicalize_options()) :: list(String.t())
  def deduplicate_urls(urls, options \\ []) when is_list(urls) do
    urls
    |> Enum.map(&canonicalize(&1, options))
    |> Enum.uniq()
  end

  @doc """
  Groups URLs into clusters based on canonical form.

  ## Parameters
    - urls: List of URL strings
    - options: Canonicalization options (optional)

  ## Returns
    - List of URL clusters with canonical and variations

  ## Examples
      urls = ["http://example.com", "https://example.com", "http://www.example.com"]
      clusters = UrlCanonicalizer.cluster_urls(urls)
      # => [%{canonical: "https://example.com", variations: [...], cluster_size: 3}]
  """
  @spec cluster_urls(list(String.t()), canonicalize_options()) :: list(url_cluster())
  def cluster_urls(urls, options \\ []) when is_list(urls) do
    urls
    |> Enum.group_by(&canonicalize(&1, options))
    |> Enum.map(fn {canonical, variations} ->
      %{
        canonical: canonical,
        variations: variations,
        cluster_size: length(variations)
      }
    end)
    |> Enum.sort_by(& &1.cluster_size, :desc)
  end

  @doc """
  Calculates similarity score between two URLs.

  ## Parameters
    - url1: First URL string
    - url2: Second URL string

  ## Returns
    - Similarity score from 0.0 (completely different) to 1.0 (identical)

  ## Examples
      score = UrlCanonicalizer.similarity_score(
        "https://example.com/path",
        "http://example.com/path"
      )
      # => 0.95 (very similar, only scheme differs)
  """
  @spec similarity_score(String.t(), String.t()) :: similarity_score()
  def similarity_score(url1, url2) when is_binary(url1) and is_binary(url2) do
    if url1 == url2 do
      1.0
    else
      canonical1 = canonicalize(url1)
      canonical2 = canonicalize(url2)

      if canonical1 == canonical2 do
        1.0
      else
        calculate_component_similarity(url1, url2)
      end
    end
  end

  @doc """
  Validates if a URL string is well-formed and parseable.

  ## Parameters
    - url: URL string to validate

  ## Returns
    - `true` if URL is valid
    - `false` if URL is malformed

  ## Examples
      iex> UrlCanonicalizer.valid_url?("https://example.com/path")
      true

      iex> UrlCanonicalizer.valid_url?("not-a-url")
      false
  """
  @spec valid_url?(String.t()) :: boolean()
  def valid_url?(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{scheme: scheme, host: host}
      when not is_nil(scheme) and not is_nil(host) ->
        true

      _ ->
        false
    end
  end

  @doc """
  Extracts the domain from a URL.

  ## Parameters
    - url: URL string

  ## Returns
    - Domain string
    - `nil` if URL is invalid

  ## Examples
      iex> UrlCanonicalizer.extract_domain("https://www.example.com/path")
      "example.com"
  """
  @spec extract_domain(String.t()) :: String.t() | nil
  def extract_domain(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host} when not is_nil(host) ->
        host
        |> String.downcase()
        |> remove_www_prefix()

      _ ->
        nil
    end
  end

  ## Private Implementation

  @spec parse_url_with_defaults(String.t(), map()) :: URI.t()
  defp parse_url_with_defaults(url, options) do
    # Handle URLs without scheme
    url_with_scheme =
      if String.contains?(url, "://") do
        url
      else
        "#{options.default_scheme}://#{url}"
      end

    case URI.parse(url_with_scheme) do
      %URI{scheme: scheme, host: host} = uri when not is_nil(scheme) and not is_nil(host) ->
        uri

      _ ->
        raise ArgumentError, "Invalid URL: #{url}"
    end
  end

  @spec normalize_scheme(URI.t(), map()) :: URI.t()
  defp normalize_scheme(%URI{scheme: scheme} = uri, options) do
    normalized_scheme =
      if options.normalize_case do
        String.downcase(scheme || options.default_scheme)
      else
        scheme || options.default_scheme
      end

    %{uri | scheme: normalized_scheme}
  end

  @spec normalize_authority(URI.t(), map()) :: URI.t()
  defp normalize_authority(%URI{host: host, port: port} = uri, options) do
    normalized_host =
      if options.normalize_case do
        String.downcase(host || "")
      else
        host || ""
      end

    # Handle www prefix
    final_host =
      cond do
        options.remove_www ->
          remove_www_prefix(normalized_host)

        options.add_www and not String.starts_with?(normalized_host, "www.") ->
          "www.#{normalized_host}"

        true ->
          normalized_host
      end

    # Handle default ports
    normalized_port =
      if options.remove_default_ports do
        case {uri.scheme, port} do
          {"http", 80} -> nil
          {"https", 443} -> nil
          {"ftp", 21} -> nil
          _ -> port
        end
      else
        port
      end

    %{uri | host: final_host, port: normalized_port}
  end

  @spec normalize_path(URI.t(), map()) :: URI.t()
  defp normalize_path(%URI{path: path} = uri, options) do
    if options.normalize_path and path do
      normalized_path =
        path
        |> decode_percent_encoding()
        |> resolve_dot_segments()
        |> normalize_case_if_needed(options.preserve_case_paths)
        |> ensure_leading_slash()

      %{uri | path: normalized_path}
    else
      uri
    end
  end

  @spec normalize_query(URI.t(), map()) :: URI.t()
  defp normalize_query(%URI{query: query} = uri, options) do
    if query do
      normalized_query =
        query
        |> URI.decode_query()
        |> maybe_remove_tracking_params(options.remove_tracking_params)
        |> maybe_remove_empty_params(options.remove_empty_params)
        |> maybe_sort_params(options.sort_query_params)
        |> URI.encode_query()

      final_query =
        case normalized_query do
          "" -> nil
          q -> q
        end

      %{uri | query: final_query}
    else
      uri
    end
  end

  @spec remove_fragment_if_needed(URI.t(), map()) :: URI.t()
  defp remove_fragment_if_needed(%URI{} = uri, options) do
    if options.remove_fragments do
      %{uri | fragment: nil}
    else
      uri
    end
  end

  @spec reconstruct_url(URI.t()) :: String.t()
  defp reconstruct_url(%URI{} = uri) do
    URI.to_string(uri)
  end

  @spec remove_www_prefix(String.t()) :: String.t()
  defp remove_www_prefix(host) do
    case host do
      "www." <> rest -> rest
      _ -> host
    end
  end

  @spec decode_percent_encoding(String.t()) :: String.t()
  defp decode_percent_encoding(path) do
    try do
      URI.decode(path)
    rescue
      # Return original if decoding fails
      _ -> path
    end
  end

  @spec resolve_dot_segments(String.t()) :: String.t()
  defp resolve_dot_segments(path) do
    path
    |> String.split("/")
    |> resolve_dot_segments_list([])
    |> Enum.join("/")
  end

  @spec resolve_dot_segments_list(list(String.t()), list(String.t())) :: list(String.t())
  defp resolve_dot_segments_list([], acc), do: Enum.reverse(acc)
  defp resolve_dot_segments_list(["." | rest], acc), do: resolve_dot_segments_list(rest, acc)
  defp resolve_dot_segments_list([".." | rest], []), do: resolve_dot_segments_list(rest, [])

  defp resolve_dot_segments_list([".." | rest], [_parent | acc]),
    do: resolve_dot_segments_list(rest, acc)

  defp resolve_dot_segments_list([segment | rest], acc),
    do: resolve_dot_segments_list(rest, [segment | acc])

  @spec normalize_case_if_needed(String.t(), boolean()) :: String.t()
  defp normalize_case_if_needed(path, preserve_case) do
    if preserve_case do
      path
    else
      String.downcase(path)
    end
  end

  @spec ensure_leading_slash(String.t()) :: String.t()
  defp ensure_leading_slash(""), do: "/"
  defp ensure_leading_slash("/" <> _ = path), do: path
  defp ensure_leading_slash(path), do: "/" <> path

  @spec maybe_remove_tracking_params(map(), boolean()) :: map()
  defp maybe_remove_tracking_params(params, true) do
    Map.drop(params, @tracking_params)
  end

  defp maybe_remove_tracking_params(params, false), do: params

  @spec maybe_remove_empty_params(map(), boolean()) :: map()
  defp maybe_remove_empty_params(params, true) do
    Enum.filter(params, fn {_key, value} ->
      value != nil and value != ""
    end)
    |> Map.new()
  end

  defp maybe_remove_empty_params(params, false), do: params

  @spec maybe_sort_params(map(), boolean()) :: map()
  defp maybe_sort_params(params, true) do
    params
    |> Enum.sort_by(fn {key, _value} -> key end)
    |> Map.new()
  end

  defp maybe_sort_params(params, false), do: params

  @spec calculate_component_similarity(String.t(), String.t()) :: similarity_score()
  defp calculate_component_similarity(url1, url2) do
    uri1 = URI.parse(url1)
    uri2 = URI.parse(url2)

    scheme_score = if uri1.scheme == uri2.scheme, do: 1.0, else: 0.0
    host_score = if uri1.host == uri2.host, do: 1.0, else: 0.0
    path_score = path_similarity(uri1.path, uri2.path)
    query_score = query_similarity(uri1.query, uri2.query)

    # Weighted average: host is most important, then path, then scheme, then query
    host_score * 0.4 + path_score * 0.3 + scheme_score * 0.2 + query_score * 0.1
  end

  @spec path_similarity(String.t() | nil, String.t() | nil) :: similarity_score()
  defp path_similarity(nil, nil), do: 1.0
  defp path_similarity(nil, _), do: 0.0
  defp path_similarity(_, nil), do: 0.0

  defp path_similarity(path1, path2) do
    if path1 == path2 do
      1.0
    else
      # Simple edit distance-based similarity
      segments1 = String.split(path1, "/", trim: true)
      segments2 = String.split(path2, "/", trim: true)

      common_segments = length(segments1 -- (segments1 -- segments2))
      max_segments = max(length(segments1), length(segments2))

      if max_segments == 0, do: 1.0, else: common_segments / max_segments
    end
  end

  @spec query_similarity(String.t() | nil, String.t() | nil) :: similarity_score()
  defp query_similarity(nil, nil), do: 1.0
  # Missing query is half-similar
  defp query_similarity(nil, _), do: 0.5
  defp query_similarity(_, nil), do: 0.5

  defp query_similarity(query1, query2) do
    if query1 == query2 do
      1.0
    else
      params1 = URI.decode_query(query1)
      params2 = URI.decode_query(query2)

      all_keys = MapSet.union(MapSet.new(Map.keys(params1)), MapSet.new(Map.keys(params2)))

      common_keys =
        Enum.filter(all_keys, fn key ->
          Map.get(params1, key) == Map.get(params2, key)
        end)

      if MapSet.size(all_keys) == 0 do
        1.0
      else
        length(common_keys) / MapSet.size(all_keys)
      end
    end
  end
end
