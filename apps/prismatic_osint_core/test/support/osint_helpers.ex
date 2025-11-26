defmodule PrismaticOsintCore.TestHelpers do
  @moduledoc """
  Test helpers for OSINT Core testing.

  Provides convenience functions for creating test fixtures,
  mocking providers/sources, and validating OSINT data structures.
  """

  alias PrismaticOsintCore.Schemas.Finding

  @doc """
  Creates a test Finding with sensible defaults.

  ## Options

    * `:title` - Finding title (default: "Test Finding")
    * `:category` - Finding category (default: :identity)
    * `:risk_level` - Risk level (default: :low)
    * `:confidence` - Confidence score 0.0-1.0 (default: 0.85)
    * `:source_type` - Source type (default: :registry)

  ## Examples

      iex> finding = TestHelpers.build_finding(title: "Email Breach Found")
      iex> finding.title
      "Email Breach Found"

  """
  def build_finding(opts \\ []) do
    Finding.new(
      title: Keyword.get(opts, :title, "Test Finding"),
      snippet: Keyword.get(opts, :snippet, "Test finding snippet"),
      category: Keyword.get(opts, :category, :identity),
      risk_level: Keyword.get(opts, :risk_level, :low),
      confidence: Keyword.get(opts, :confidence, 0.85),
      source_type: Keyword.get(opts, :source_type, :registry),
      source_ref: Keyword.get(opts, :source_ref, "https://example.com/source"),
      metadata: Keyword.get(opts, :metadata, %{test: true})
    )
  end

  @doc """
  Creates multiple test findings.
  """
  def build_findings(count, opts \\ []) when count > 0 do
    Enum.map(1..count, fn i ->
      build_finding(Keyword.merge(opts, title: "Test Finding #{i}"))
    end)
  end

  @doc """
  Validates that a finding has all required fields.
  """
  def valid_finding?(%Finding{} = finding) do
    Finding.valid?(finding)
  end

  def valid_finding?(_), do: false

  @doc """
  Creates a mock provider state for testing.
  """
  def mock_provider_state(opts \\ []) do
    %{
      api_key: Keyword.get(opts, :api_key, "test-api-key"),
      base_url: Keyword.get(opts, :base_url, "https://api.example.com"),
      timeout: Keyword.get(opts, :timeout, 5_000),
      rate_limit: Keyword.get(opts, :rate_limit, 10)
    }
  end

  @doc """
  Creates mock OSINT search results for testing.
  """
  def mock_search_results(count \\ 5) do
    Enum.map(1..count, fn i ->
      %{
        title: "Search Result #{i}",
        url: "https://example.com/result/#{i}",
        snippet: "This is the snippet for result #{i}",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        relevance_score: :rand.uniform() * 0.5 + 0.5
      }
    end)
  end

  @doc """
  Waits for async operations to complete with timeout.

  Uses receive/after pattern instead of Process.sleep for better test hygiene.
  """
  def wait_for_async(timeout_ms \\ 100) do
    receive do
      _ -> :ok
    after
      timeout_ms -> :ok
    end
  end

  @doc """
  Creates a test subject for investigation.
  """
  def test_subject(type \\ :email) do
    case type do
      :email -> "test@example.com"
      :domain -> "example.com"
      :ip -> "192.168.1.1"
      :phone -> "+420123456789"
      :ico -> "12345678"
      :person -> "Jan Novak"
      _ -> "test-subject"
    end
  end
end
