#!/usr/bin/env elixir

# European OSINT Sources Validation Script
# Purpose: Validate URLs, APIs, and metadata quality for European OSINT sources
# Classification: Production Quality Assurance Tool

Mix.install([
  {:req, "~> 0.5.0"},
  {:jason, "~> 1.4"}
])

defmodule EuropeanOSINTValidator do
  @moduledoc """
  Validates European OSINT sources for enterprise production readiness.

  Validation includes:
  - URL accessibility (HTTP status codes)
  - API endpoint verification
  - Metadata completeness
  - Elixir code syntax validation
  """

  @base_path ".claude/knowledge/06-osint/27k-sources"
  @european_countries ["AT", "BE", "CH", "CZ", "DE", "DK", "ES", "FI", "FR", "GB", "IT", "NL", "NO", "PL", "RU", "SE", "SK", "UA", "EU"]
  @critical_categories ["01-government", "02-business", "03-legal", "04-financial"]

  @doc """
  Main validation entry point.
  """
  def run(opts \\ []) do
    IO.puts("\n=== European OSINT Sources Validation ===\n")
    IO.puts("Timestamp: #{DateTime.utc_now()}")
    IO.puts("Scope: #{length(@european_countries)} European countries/regions")
    IO.puts("Critical Categories: #{Enum.join(@critical_categories, ", ")}\n")

    countries = Keyword.get(opts, :countries, @european_countries)
    categories = Keyword.get(opts, :categories, @critical_categories)
    limit = Keyword.get(opts, :limit, 20)

    results = validate_countries(countries, categories, limit)
    generate_report(results)
  end

  @doc """
  Validate sources for specified countries and categories.
  """
  def validate_countries(countries, categories, limit) do
    countries
    |> Enum.flat_map(fn country ->
      IO.puts("🌍 Validating #{country}...")
      validate_country(country, categories, limit)
    end)
  end

  defp validate_country(country, categories, limit) do
    country_path = Path.join(@base_path, country)

    if File.dir?(country_path) do
      categories
      |> Enum.flat_map(fn category ->
        validate_category(country, category, limit)
      end)
    else
      IO.puts("  ⚠️  Country directory not found: #{country_path}")
      []
    end
  end

  defp validate_category(country, category, limit) do
    category_path = Path.join([@base_path, country, category])

    if File.dir?(category_path) do
      category_path
      |> find_source_files()
      |> Enum.take(limit)
      |> Enum.map(fn file_path ->
        validate_source_file(country, category, file_path)
      end)
    else
      []
    end
  end

  defp find_source_files(category_path) do
    Path.join(category_path, "**/*.md")
    |> Path.wildcard()
    |> Enum.filter(fn path -> not String.contains?(path, "README.md") end)
  end

  @doc """
  Validate individual source file.
  """
  def validate_source_file(country, category, file_path) do
    content = File.read!(file_path)
    source_name = Path.basename(file_path, ".md")

    IO.puts("  📄 #{source_name}")

    %{
      country: country,
      category: category,
      file: file_path,
      source_name: source_name,
      metadata: extract_metadata(content),
      url_validation: validate_urls(content),
      api_validation: validate_apis(content),
      code_validation: validate_elixir_code(content),
      gdpr_compliance: check_gdpr_metadata(content)
    }
  end

  @doc """
  Extract metadata from markdown frontmatter and headers.
  """
  def extract_metadata(content) do
    %{
      has_official_url: extract_field(content, "Official URL"),
      has_api_url: extract_field(content, "API URL"),
      status: extract_field(content, "Status"),
      last_updated: extract_field(content, "Last Updated"),
      data_format: extract_field(content, "Data Format"),
      access_level: extract_field(content, "Access Level")
    }
  end

  defp extract_field(content, field_name) do
    case Regex.run(~r/\*\*#{field_name}\*\*:\s*(.+)/, content) do
      [_, value] -> String.trim(value)
      nil -> nil
    end
  end

  @doc """
  Validate URL accessibility.
  """
  def validate_urls(content) do
    urls = extract_urls(content)

    results = Enum.map(urls, fn url ->
      case check_url(url) do
        {:ok, status} ->
          IO.puts("    ✅ #{url} (#{status})")
          %{url: url, status: :ok, http_status: status}
        {:error, reason} ->
          IO.puts("    ❌ #{url} (#{inspect(reason)})")
          %{url: url, status: :error, reason: reason}
      end
    end)

    %{
      total: length(urls),
      validated: length(urls),
      accessible: Enum.count(results, fn r -> r.status == :ok end),
      errors: Enum.count(results, fn r -> r.status == :error end),
      results: results
    }
  end

  defp extract_urls(content) do
    # Extract URLs from Official URL and primary source fields
    content
    |> String.split("\n")
    |> Enum.filter(fn line ->
      String.contains?(line, "Official URL") or
      String.contains?(line, "Primary URL") or
      String.contains?(line, "API URL")
    end)
    |> Enum.flat_map(fn line ->
      Regex.scan(~r/https?:\/\/[^\s\)]+/, line)
      |> Enum.map(fn [url] -> String.trim(url) end)
    end)
    |> Enum.uniq()
  end

  defp check_url(url, timeout \\ 5000) do
    try do
      case Req.head(url, connect_options: [timeout: timeout], retry: false) do
        {:ok, %{status: status}} when status in 200..299 ->
          {:ok, status}
        {:ok, %{status: status}} when status in 300..399 ->
          {:ok, status}
        {:ok, %{status: status}} ->
          {:error, {:http_status, status}}
        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e -> {:error, {:exception, e}}
    end
  end

  @doc """
  Validate API endpoints.
  """
  def validate_apis(content) do
    api_urls = extract_api_urls(content)

    if length(api_urls) > 0 do
      IO.puts("    🔌 Found #{length(api_urls)} API endpoint(s)")
      %{
        has_api: true,
        api_count: length(api_urls),
        api_urls: api_urls,
        verification_needed: true
      }
    else
      %{
        has_api: false,
        api_count: 0,
        api_urls: [],
        verification_needed: false
      }
    end
  end

  defp extract_api_urls(content) do
    content
    |> String.split("\n")
    |> Enum.filter(fn line -> String.contains?(line, "API") end)
    |> Enum.flat_map(fn line ->
      Regex.scan(~r/https?:\/\/[^\s\)]+/, line)
      |> Enum.map(fn [url] -> String.trim(url) end)
    end)
    |> Enum.uniq()
  end

  @doc """
  Validate Elixir code syntax.
  """
  def validate_elixir_code(content) do
    code_blocks = extract_code_blocks(content, "elixir")

    issues = Enum.flat_map(code_blocks, fn code ->
      check_elixir_syntax(code)
    end)

    if length(issues) > 0 do
      IO.puts("    ⚠️  Found #{length(issues)} Elixir syntax issue(s)")
      Enum.each(issues, fn issue -> IO.puts("       - #{issue}") end)
    end

    %{
      has_code: length(code_blocks) > 0,
      code_blocks: length(code_blocks),
      syntax_issues: issues,
      valid: length(issues) == 0
    }
  end

  defp extract_code_blocks(content, language) do
    Regex.scan(~r/```#{language}\n(.+?)\n```/s, content)
    |> Enum.map(fn [_, code] -> code end)
  end

  defp check_elixir_syntax(code) do
    issues = []

    # Check for invalid module names (hyphens)
    issues = if Regex.match?(~r/defmodule\s+\w+\.\w+-\w+/, code) do
      ["Invalid module name contains hyphens" | issues]
    else
      issues
    end

    # Check for other common issues
    issues = if String.contains?(code, "defmodule") and not String.contains?(code, "end") do
      ["Missing 'end' keyword" | issues]
    else
      issues
    end

    issues
  end

  @doc """
  Check for GDPR compliance metadata.
  """
  def check_gdpr_metadata(content) do
    has_gdpr = String.contains?(content, "GDPR") or
               String.contains?(content, "Data Protection") or
               String.contains?(content, "Privacy")

    %{
      has_gdpr_metadata: has_gdpr,
      compliance_level: if(has_gdpr, do: "documented", else: "unknown")
    }
  end

  @doc """
  Generate validation report.
  """
  def generate_report(results) do
    IO.puts("\n=== Validation Report Summary ===\n")

    total_sources = length(results)
    accessible_urls = Enum.count(results, fn r -> r.url_validation.accessible > 0 end)
    with_apis = Enum.count(results, fn r -> r.api_validation.has_api end)
    syntax_issues = Enum.count(results, fn r -> not r.code_validation.valid end)
    with_gdpr = Enum.count(results, fn r -> r.gdpr_compliance.has_gdpr_metadata end)

    IO.puts("Total Sources Validated: #{total_sources}")
    IO.puts("Sources with Accessible URLs: #{accessible_urls} (#{percentage(accessible_urls, total_sources)}%)")
    IO.puts("Sources with API Endpoints: #{with_apis} (#{percentage(with_apis, total_sources)}%)")
    IO.puts("Sources with Elixir Syntax Issues: #{syntax_issues} (#{percentage(syntax_issues, total_sources)}%)")
    IO.puts("Sources with GDPR Metadata: #{with_gdpr} (#{percentage(with_gdpr, total_sources)}%)")

    # Save detailed results
    save_results(results)

    IO.puts("\n✅ Validation complete!")
  end

  defp percentage(count, total) when total > 0, do: Float.round(count / total * 100, 1)
  defp percentage(_count, _total), do: 0.0

  defp save_results(results) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    report_path = "tmp/self/reports/european-osint-validation-#{timestamp}.json"

    File.mkdir_p!("tmp/self/reports")
    File.write!(report_path, Jason.encode!(results, pretty: true))

    IO.puts("\n📊 Detailed results saved to: #{report_path}")
  end
end

# Run validation if executed directly
if System.argv() != [] do
  opts = case System.argv() do
    ["--quick"] ->
      [countries: ["CZ", "DE"], categories: ["01-government"], limit: 5]
    ["--full"] ->
      [limit: 100]
    _ ->
      [limit: 20]
  end

  EuropeanOSINTValidator.run(opts)
else
  IO.puts("Usage:")
  IO.puts("  elixir scripts/validate_european_osint_sources.exs           # Default validation (20 sources per category)")
  IO.puts("  elixir scripts/validate_european_osint_sources.exs --quick   # Quick test (CZ, DE government only)")
  IO.puts("  elixir scripts/validate_european_osint_sources.exs --full    # Full validation (100 sources per category)")
end
