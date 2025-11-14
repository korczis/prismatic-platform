defmodule Prismatic.OSINT.Enrichment.MetadataParser do
  @moduledoc """
  Parses metadata from OSINT source file paths and content.

  Extracts structured metadata from the directory hierarchy:
  `{country}/{category}/{subcategory}/{application}.md`

  ## Examples

      iex> MetadataParser.parse_path("/path/CZ/01-government/01-registries/01-business-register.md", "/path")
      {:ok, %{
        country: "CZ",
        category: "01-government",
        subcategory: "01-registries",
        application: "01-business-register"
      }}
  """

  @type metadata :: %{
          country: String.t(),
          country_name: String.t(),
          category: String.t(),
          category_name: String.t(),
          subcategory: String.t(),
          subcategory_name: String.t(),
          application: String.t(),
          application_name: String.t(),
          source_name: String.t()
        }

  @country_names %{
    "AT" => "Austria",
    "BE" => "Belgium",
    "BG" => "Bulgaria",
    "HR" => "Croatia",
    "CY" => "Cyprus",
    "CZ" => "Czech Republic",
    "DK" => "Denmark",
    "EE" => "Estonia",
    "FI" => "Finland",
    "FR" => "France",
    "DE" => "Germany",
    "GR" => "Greece",
    "HU" => "Hungary",
    "IE" => "Ireland",
    "IT" => "Italy",
    "LV" => "Latvia",
    "LT" => "Lithuania",
    "LU" => "Luxembourg",
    "MT" => "Malta",
    "NL" => "Netherlands",
    "PL" => "Poland",
    "PT" => "Portugal",
    "RO" => "Romania",
    "SK" => "Slovakia",
    "SI" => "Slovenia",
    "ES" => "Spain",
    "SE" => "Sweden",
    "GB" => "United Kingdom",
    "UK" => "United Kingdom",
    "US" => "United States",
    "CA" => "Canada"
  }

  @category_names %{
    "01-government" => "Government & Public Records",
    "02-business" => "Business & Corporate Intelligence",
    "03-legal" => "Legal & Court Systems",
    "04-financial" => "Financial Intelligence",
    "05-property" => "Property & Real Estate",
    "06-social-media" => "Social Media Intelligence",
    "07-news-media" => "News & Media Sources",
    "08-academic" => "Academic & Research",
    "09-technology" => "Technology & Infrastructure",
    "10-security" => "Security & Law Enforcement"
  }

  @doc """
  Parses metadata from a file path relative to the base directory.

  ## Parameters

    * `file_path` - Absolute file path to the source file
    * `base_dir` - Base directory for the OSINT sources

  ## Returns

    * `{:ok, metadata}` - Successfully parsed metadata
    * `{:error, reason}` - Failed to parse metadata
  """
  @spec parse_path(String.t(), String.t()) :: {:ok, metadata()} | {:error, term()}
  def parse_path(file_path, base_dir) do
    relative_path = Path.relative_to(file_path, base_dir)

    parts =
      relative_path
      |> Path.split()
      |> Enum.reject(&(&1 == "."))

    case parts do
      [country, category, subcategory, file_name] ->
        application = Path.basename(file_name, ".md")

        metadata = %{
          country: country,
          country_name: Map.get(@country_names, country, country),
          category: category,
          category_name: Map.get(@category_names, category, humanize(category)),
          subcategory: subcategory,
          subcategory_name: humanize(subcategory),
          application: application,
          application_name: humanize(application),
          source_name: humanize(application),
          file_path: file_path,
          relative_path: relative_path
        }

        {:ok, metadata}

      _ ->
        {:error, {:invalid_path_structure, relative_path}}
    end
  end

  @doc """
  Parses front matter from markdown content (if present).

  Extracts YAML front matter delimited by `---`.

  ## Examples

      iex> content = \"\"\"
      ...> ---
      ...> title: Business Register
      ...> url: https://example.com
      ...> ---
      ...> # Content
      ...> \"\"\"
      iex> MetadataParser.parse_front_matter(content)
      {:ok, %{title: "Business Register", url: "https://example.com"}, "# Content\\n"}
  """
  @spec parse_front_matter(String.t()) :: {:ok, map(), String.t()} | {:error, term()}
  def parse_front_matter(content) do
    case Regex.run(~r/^---\s*\n(.*?)\n---\s*\n(.*)$/s, content) do
      [_, yaml_content, remaining_content] ->
        metadata = parse_yaml_simple(yaml_content)
        {:ok, metadata, remaining_content}

      nil ->
        {:ok, %{}, content}
    end
  end

  @doc """
  Enriches metadata with additional context from content.

  Extracts URLs, API endpoints, and other metadata from the actual content.
  """
  @spec enrich_from_content(metadata(), String.t()) :: metadata()
  def enrich_from_content(metadata, content) do
    urls = extract_urls(content)
    apis = extract_api_endpoints(content)

    metadata
    |> Map.put(:urls, urls)
    |> Map.put(:api_endpoints, apis)
    |> Map.put(:has_code_examples, String.contains?(content, "```"))
    |> Map.put(:word_count, count_words(content))
    |> Map.put(:estimated_read_time, estimate_read_time(content))
  end

  # Private Functions

  defp humanize(str) do
    str
    |> String.replace(~r/^\d+-/, "")
    |> String.replace("-", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp parse_yaml_simple(yaml_content) do
    yaml_content
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.reduce(%{}, fn line, acc ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          # SECURITY: Use string keys instead of creating arbitrary atoms to prevent atom table exhaustion
          key = String.trim(key)
          value = String.trim(value)
          Map.put(acc, key, value)

        _ ->
          acc
      end
    end)
  end

  defp extract_urls(content) do
    ~r/https?:\/\/[^\s\)]+/
    |> Regex.scan(content)
    |> Enum.map(&hd/1)
    |> Enum.uniq()
  end

  defp extract_api_endpoints(content) do
    content
    |> extract_urls()
    |> Enum.filter(&String.contains?(&1, ["api", "API", "/v1/", "/v2/"]))
  end

  defp count_words(content) do
    content
    |> String.split(~r/\s+/)
    |> Enum.reject(&(&1 == ""))
    |> length()
  end

  defp estimate_read_time(content) do
    words = count_words(content)
    # Average reading speed: 200 words per minute
    Float.ceil(words / 200)
  end
end
