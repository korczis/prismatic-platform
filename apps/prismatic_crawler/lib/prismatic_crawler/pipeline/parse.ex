defmodule PrismaticCrawler.Pipeline.Parse do
  @moduledoc """
  Stage 2: Parse - Extracts structured data from raw content.

  ## Features

  - **HTML Parsing** - Extracts text, metadata, links using Floki
  - **JSON Parsing** - Handles JSON content
  - **XML Parsing** - Basic XML support
  - **Text Extraction** - Plain text from various formats
  - **Metadata Extraction** - Titles, descriptions, authors, dates

  ## Usage

      iex> fetch_result = %{raw_content: "<html><title>Test</title></html>", content_type: "text/html", ...}
      iex> PrismaticCrawler.Pipeline.Parse.execute(fetch_result)
      {:ok, %{
        title: "Test",
        text_content: "...",
        metadata: %{},
        links: [],
        parsed_at: ~U[2025-01-26 12:00:00Z]
      }}

  """

  require Logger

  @typedoc "Parse result"
  @type parse_result :: %{
          title: String.t() | nil,
          text_content: String.t(),
          metadata: map(),
          links: list(String.t()),
          images: list(String.t()),
          parsed_at: DateTime.t(),
          original_url: String.t(),
          content_type: String.t()
        }

  @doc """
  Executes the parse stage - extracts structured data from raw content.

  ## Options

    * `:max_text_length` - Maximum text length to extract (default: 1_000_000)
    * `:extract_links` - Whether to extract links (default: true)
    * `:extract_images` - Whether to extract image URLs (default: true)

  ## Returns

    * `{:ok, parse_result}` - Content parsed successfully
    * `{:error, reason}` - Parsing failed

  """
  @spec execute(map(), keyword()) :: {:ok, parse_result()} | {:error, term()}
  def execute(fetch_result, opts \\ []) when is_map(fetch_result) do
    max_length = Keyword.get(opts, :max_text_length, 1_000_000)
    extract_links? = Keyword.get(opts, :extract_links, true)
    extract_images? = Keyword.get(opts, :extract_images, true)

    content_type = Map.get(fetch_result, :content_type, "text/html")
    raw_content = Map.get(fetch_result, :raw_content, "")
    url = Map.get(fetch_result, :url, "")

    Logger.debug("[Pipeline.Parse] Parsing content type: #{content_type}")

    try do
      result =
        case content_type do
          "text/html" <> _ ->
            parse_html(raw_content, url, extract_links?, extract_images?, max_length)

          "application/json" <> _ ->
            parse_json(raw_content, url)

          "application/xml" <> _ ->
            parse_xml(raw_content, url)

          "text/plain" <> _ ->
            parse_plain_text(raw_content, url, max_length)

          _ ->
            # Default to text extraction
            parse_plain_text(raw_content, url, max_length)
        end

      result = Map.merge(result, %{
        parsed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        original_url: url,
        content_type: content_type
      })

      Logger.info(
        "[Pipeline.Parse] Successfully parsed #{byte_size(result.text_content)} bytes of text"
      )

      {:ok, result}
    rescue
      error ->
        Logger.error("[Pipeline.Parse] Failed to parse content: #{inspect(error)}")
        {:error, {:parse_error, error}}
    end
  end

  # Private Functions

  @spec parse_html(binary(), String.t(), boolean(), boolean(), non_neg_integer()) :: map()
  defp parse_html(html, url, extract_links?, extract_images?, max_length) do
    {:ok, document} = Floki.parse_document(html)

    title = extract_title(document)
    text_content = extract_text_content(document, max_length)
    metadata = extract_metadata(document)
    links = if extract_links?, do: extract_links(document, url), else: []
    images = if extract_images?, do: extract_images(document, url), else: []

    %{
      title: title,
      text_content: text_content,
      metadata: metadata,
      links: links,
      images: images
    }
  end

  @spec parse_json(binary(), String.t()) :: map()
  defp parse_json(json_string, url) do
    case Jason.decode(json_string) do
      {:ok, data} ->
        # Extract text from JSON structure
        text = extract_json_text(data)

        %{
          title: extract_json_title(data),
          text_content: text,
          metadata: %{json_data: data},
          links: [],
          images: []
        }

      {:error, _reason} ->
        # Fallback to plain text
        parse_plain_text(json_string, url, 1_000_000)
    end
  end

  @spec parse_xml(binary(), String.t()) :: map()
  defp parse_xml(xml_string, _url) do
    # Basic XML parsing - extract text content
    text =
      xml_string
      |> String.replace(~r/<[^>]+>/, " ")
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    %{
      title: nil,
      text_content: text,
      metadata: %{},
      links: [],
      images: []
    }
  end

  @spec parse_plain_text(binary(), String.t(), non_neg_integer()) :: map()
  defp parse_plain_text(text, _url, max_length) do
    cleaned_text =
      text
      |> String.slice(0, max_length)
      |> String.trim()

    %{
      title: nil,
      text_content: cleaned_text,
      metadata: %{},
      links: [],
      images: []
    }
  end

  @spec extract_title(list()) :: String.t() | nil
  defp extract_title(document) do
    case Floki.find(document, "title") do
      [] ->
        # Try h1 as fallback
        case Floki.find(document, "h1") do
          [] -> nil
          [h1 | _] -> Floki.text(h1) |> String.trim()
        end

      [title | _] ->
        Floki.text(title) |> String.trim()
    end
  end

  @spec extract_text_content(list(), non_neg_integer()) :: String.t()
  defp extract_text_content(document, max_length) do
    # Remove script and style tags
    document
    |> Floki.filter_out("script, style, noscript")
    |> Floki.find("body")
    |> Floki.text()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.slice(0, max_length)
  end

  @spec extract_metadata(list()) :: map()
  defp extract_metadata(document) do
    meta_tags = Floki.find(document, "meta")

    Enum.reduce(meta_tags, %{}, fn meta, acc ->
      case Floki.attribute(meta, "name") do
        [name] ->
          case Floki.attribute(meta, "content") do
            [content] -> Map.put(acc, name, content)
            _ -> acc
          end

        _ ->
          # Try property attribute (for Open Graph)
          case Floki.attribute(meta, "property") do
            [property] ->
              case Floki.attribute(meta, "content") do
                [content] -> Map.put(acc, property, content)
                _ -> acc
              end

            _ ->
              acc
          end
      end
    end)
  end

  @spec extract_links(list(), String.t()) :: list(String.t())
  defp extract_links(document, base_url) do
    document
    |> Floki.find("a")
    |> Enum.map(fn link ->
      case Floki.attribute(link, "href") do
        [href] -> absolutize_url(href, base_url)
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  @spec extract_images(list(), String.t()) :: list(String.t())
  defp extract_images(document, base_url) do
    document
    |> Floki.find("img")
    |> Enum.map(fn img ->
      case Floki.attribute(img, "src") do
        [src] -> absolutize_url(src, base_url)
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  @spec absolutize_url(String.t(), String.t()) :: String.t()
  defp absolutize_url(url, base_url) do
    uri = URI.parse(url)
    base_uri = URI.parse(base_url)

    cond do
      # Already absolute
      uri.scheme != nil ->
        url

      # Protocol-relative
      String.starts_with?(url, "//") ->
        "#{base_uri.scheme}:#{url}"

      # Absolute path
      String.starts_with?(url, "/") ->
        "#{base_uri.scheme}://#{base_uri.host}#{url}"

      # Relative path
      true ->
        "#{base_uri.scheme}://#{base_uri.host}/#{url}"
    end
  end

  @spec extract_json_title(map()) :: String.t() | nil
  defp extract_json_title(data) when is_map(data) do
    # Try common title fields
    Map.get(data, "title") || Map.get(data, "name") || Map.get(data, "headline")
  end

  defp extract_json_title(_), do: nil

  @spec extract_json_text(term()) :: String.t()
  defp extract_json_text(data) when is_binary(data), do: data
  defp extract_json_text(data) when is_number(data), do: to_string(data)
  defp extract_json_text(data) when is_boolean(data), do: to_string(data)
  defp extract_json_text(data) when is_list(data) do
    data
    |> Enum.map(&extract_json_text/1)
    |> Enum.join(" ")
  end

  defp extract_json_text(data) when is_map(data) do
    data
    |> Map.values()
    |> Enum.map(&extract_json_text/1)
    |> Enum.join(" ")
  end

  defp extract_json_text(_), do: ""
end
