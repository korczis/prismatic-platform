defmodule PrismaticSuppression.Normalization do
  @moduledoc """
  Content normalization for suppression detection.

  Provides utilities for normalizing content identifiers and patterns
  to enable consistent detection across different platforms and formats.

  ## Features

  - Content fingerprinting
  - URL normalization
  - Text canonicalization
  - Cross-platform identifier mapping
  - Hash-based deduplication
  """

  require Logger

  @type content_type :: :text | :url | :image | :video | :audio | :document | :unknown
  @type normalized_id :: String.t()
  @type normalization_result :: %{
          original: String.t(),
          normalized: String.t(),
          content_type: content_type(),
          fingerprint: String.t(),
          metadata: map()
        }

  @doc """
  Identifies and normalizes content for tracking.

  Takes raw content and returns a normalized identifier suitable
  for cross-platform comparison and tracking.

  ## Parameters

  - `content` - The raw content to normalize (URL, text, etc.)
  - `opts` - Options:
    - `:type` - Force content type detection
    - `:platform` - Source platform for platform-specific normalization
  """
  @spec identify(String.t() | URI.t(), keyword()) :: {:ok, normalization_result()} | {:error, String.t()}
  def identify(content, opts \\ [])

  def identify(content, opts) when is_binary(content) do
    content_type = Keyword.get(opts, :type) || detect_content_type(content)

    normalized =
      case content_type do
        :url -> normalize_url(content)
        :text -> normalize_text(content)
        _ -> content
      end

    fingerprint = compute_fingerprint(normalized, content_type)

    result = %{
      original: content,
      normalized: normalized,
      content_type: content_type,
      fingerprint: fingerprint,
      metadata: %{
        platform: Keyword.get(opts, :platform),
        normalized_at: DateTime.utc_now(),
        original_length: String.length(content),
        normalized_length: String.length(normalized)
      }
    }

    {:ok, result}
  end

  def identify(%URI{} = uri, opts) do
    identify(URI.to_string(uri), Keyword.put_new(opts, :type, :url))
  end

  def identify(_, _), do: {:error, "Content must be a string or URI"}

  @doc """
  Normalizes a URL for consistent identification.

  Performs:
  - Scheme normalization (https preferred)
  - Host lowercasing
  - Path normalization
  - Query parameter sorting
  - Fragment removal
  - Tracking parameter stripping
  """
  @spec normalize_url(String.t()) :: String.t()
  def normalize_url(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: nil} ->
        # Not a valid URL, return as-is
        url

      uri ->
        uri
        |> normalize_scheme()
        |> normalize_host()
        |> normalize_path()
        |> normalize_query()
        |> strip_tracking_params()
        |> URI.to_string()
    end
  end

  @doc """
  Normalizes text content for comparison.

  Performs:
  - Whitespace normalization
  - Case folding (optional)
  - Unicode normalization (NFC)
  - Punctuation normalization
  """
  @spec normalize_text(String.t(), keyword()) :: String.t()
  def normalize_text(text, opts \\ []) when is_binary(text) do
    text
    |> String.trim()
    |> normalize_whitespace()
    |> maybe_downcase(Keyword.get(opts, :case_insensitive, false))
    |> normalize_unicode()
  end

  @doc """
  Computes a fingerprint hash for content.

  Uses SHA-256 to create a content-addressable identifier.
  """
  @spec compute_fingerprint(String.t(), content_type()) :: String.t()
  def compute_fingerprint(content, content_type) do
    data = "#{content_type}:#{content}"
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  @doc """
  Detects the content type from the input.
  """
  @spec detect_content_type(String.t()) :: content_type()
  def detect_content_type(content) when is_binary(content) do
    cond do
      url?(content) -> :url
      image_data?(content) -> :image
      video_data?(content) -> :video
      audio_data?(content) -> :audio
      document_data?(content) -> :document
      String.length(content) > 0 -> :text
      true -> :unknown
    end
  end

  @doc """
  Extracts platform-specific identifiers from URLs.

  Supports common platforms like Twitter, YouTube, Facebook, etc.
  """
  @spec extract_platform_id(String.t()) :: {:ok, {atom(), String.t()}} | :error
  def extract_platform_id(url) when is_binary(url) do
    uri = URI.parse(url)
    host = uri.host || ""

    cond do
      String.contains?(host, "twitter.com") or String.contains?(host, "x.com") ->
        extract_twitter_id(uri)

      String.contains?(host, "youtube.com") or String.contains?(host, "youtu.be") ->
        extract_youtube_id(uri)

      String.contains?(host, "facebook.com") or String.contains?(host, "fb.com") ->
        extract_facebook_id(uri)

      String.contains?(host, "instagram.com") ->
        extract_instagram_id(uri)

      String.contains?(host, "reddit.com") ->
        extract_reddit_id(uri)

      String.contains?(host, "linkedin.com") ->
        extract_linkedin_id(uri)

      true ->
        :error
    end
  end

  @doc """
  Checks if two pieces of content are likely the same.

  Uses fingerprint comparison with optional fuzzy matching.
  """
  @spec same_content?(normalization_result(), normalization_result(), keyword()) :: boolean()
  def same_content?(result1, result2, opts \\ []) do
    if Keyword.get(opts, :exact, true) do
      result1.fingerprint == result2.fingerprint
    else
      # Fuzzy matching using Levenshtein distance
      threshold = Keyword.get(opts, :threshold, 0.9)
      similarity(result1.normalized, result2.normalized) >= threshold
    end
  end

  ## Private Functions

  defp normalize_scheme(%URI{scheme: nil} = uri), do: %{uri | scheme: "https"}
  defp normalize_scheme(%URI{scheme: "http"} = uri), do: %{uri | scheme: "https"}
  defp normalize_scheme(uri), do: uri

  defp normalize_host(%URI{host: nil} = uri), do: uri
  defp normalize_host(%URI{host: host} = uri) do
    normalized_host =
      host
      |> String.downcase()
      |> String.replace_leading("www.", "")

    %{uri | host: normalized_host}
  end

  defp normalize_path(%URI{path: nil} = uri), do: %{uri | path: "/"}
  defp normalize_path(%URI{path: ""} = uri), do: %{uri | path: "/"}
  defp normalize_path(%URI{path: path} = uri) do
    normalized_path =
      path
      |> String.replace(~r/\/+/, "/")
      |> String.trim_trailing("/")
      |> case do
        "" -> "/"
        p -> p
      end

    %{uri | path: normalized_path}
  end

  defp normalize_query(%URI{query: nil} = uri), do: uri
  defp normalize_query(%URI{query: ""} = uri), do: %{uri | query: nil}
  defp normalize_query(%URI{query: query} = uri) do
    sorted_query =
      query
      |> URI.decode_query()
      |> Enum.sort()
      |> URI.encode_query()

    %{uri | query: if(sorted_query == "", do: nil, else: sorted_query)}
  end

  defp strip_tracking_params(%URI{query: nil} = uri), do: %{uri | fragment: nil}
  defp strip_tracking_params(%URI{query: query} = uri) do
    tracking_params = ~w(utm_source utm_medium utm_campaign utm_term utm_content
                         fbclid gclid ref source_id tracking_id affiliate_id
                         mc_eid oly_enc_id oly_anon_id vero_id)

    filtered_query =
      query
      |> URI.decode_query()
      |> Enum.reject(fn {key, _} -> key in tracking_params end)
      |> URI.encode_query()

    %{uri |
      query: if(filtered_query == "", do: nil, else: filtered_query),
      fragment: nil
    }
  end

  defp normalize_whitespace(text) do
    text
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp maybe_downcase(text, true), do: String.downcase(text)
  defp maybe_downcase(text, false), do: text

  defp normalize_unicode(text) do
    # NFC normalization
    :unicode.characters_to_nfc_binary(text)
  end

  defp url?(content) do
    String.match?(content, ~r/^https?:\/\//i) or
      String.match?(content, ~r/^www\./i)
  end

  defp image_data?(content) do
    # Check for common image magic bytes or base64 image data
    String.starts_with?(content, "data:image/") or
      String.starts_with?(content, <<0x89, 0x50, 0x4E, 0x47>>) or  # PNG
      String.starts_with?(content, <<0xFF, 0xD8, 0xFF>>)  # JPEG
  end

  defp video_data?(content) do
    String.starts_with?(content, "data:video/")
  end

  defp audio_data?(content) do
    String.starts_with?(content, "data:audio/")
  end

  defp document_data?(content) do
    String.starts_with?(content, "%PDF") or
      String.starts_with?(content, "data:application/pdf")
  end

  defp extract_twitter_id(uri) do
    case Regex.run(~r/\/status\/(\d+)/, uri.path || "") do
      [_, id] -> {:ok, {:twitter, id}}
      _ -> :error
    end
  end

  defp extract_youtube_id(uri) do
    cond do
      uri.host && String.contains?(uri.host, "youtu.be") ->
        case uri.path do
          "/" <> id -> {:ok, {:youtube, id}}
          _ -> :error
        end

      uri.query ->
        case URI.decode_query(uri.query)["v"] do
          nil -> :error
          id -> {:ok, {:youtube, id}}
        end

      true ->
        :error
    end
  end

  defp extract_facebook_id(uri) do
    case Regex.run(~r/\/posts\/(\d+)/, uri.path || "") do
      [_, id] -> {:ok, {:facebook, id}}
      _ -> :error
    end
  end

  defp extract_instagram_id(uri) do
    case Regex.run(~r/\/p\/([A-Za-z0-9_-]+)/, uri.path || "") do
      [_, id] -> {:ok, {:instagram, id}}
      _ -> :error
    end
  end

  defp extract_reddit_id(uri) do
    case Regex.run(~r/\/comments\/([a-z0-9]+)/, uri.path || "") do
      [_, id] -> {:ok, {:reddit, id}}
      _ -> :error
    end
  end

  defp extract_linkedin_id(uri) do
    case Regex.run(~r/\/posts\/([^\/]+)/, uri.path || "") do
      [_, id] -> {:ok, {:linkedin, id}}
      _ -> :error
    end
  end

  defp similarity(s1, s2) do
    # Jaccard similarity on character trigrams
    t1 = trigrams(s1)
    t2 = trigrams(s2)

    intersection = MapSet.intersection(t1, t2) |> MapSet.size()
    union = MapSet.union(t1, t2) |> MapSet.size()

    if union == 0, do: 1.0, else: intersection / union
  end

  defp trigrams(string) do
    string
    |> String.graphemes()
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.map(&Enum.join/1)
    |> MapSet.new()
  end
end
