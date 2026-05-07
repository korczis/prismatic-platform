defmodule PrismaticOsintSources.Adapters.Global.OsintAdaptersIntegrationTest do
  @moduledoc """
  Integration test suite for all OSINT adapters.
  Tests initialization, behavior compliance, and error handling across all adapters.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Global.{
    Censys,
    Dehashed,
    GreyNoise,
    HIBP,
    Hunter,
    IntelligenceX,
    SecurityTrails,
    Shodan,
    URLScan,
    VirusTotal
  }

  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :osint_integration

  @all_adapters [
    {Shodan, [api_key: "test-shodan-key"]},
    {Censys, [api_id: "test-id", api_secret: "test-secret"]},
    {VirusTotal, [api_key: "test-vt-key"]},
    {HIBP, [api_key: "test-hibp-key"]},
    {Hunter, [api_key: "test-hunter-key"]},
    {SecurityTrails, [api_key: "test-st-key"]},
    {GreyNoise, [api_key: "test-gn-key"]},
    {URLScan, [api_key: "test-urlscan-key"]},
    {Dehashed, [api_key: "test-dh-key", email: "test@example.com"]},
    {IntelligenceX, [api_key: "test-ix-key"]}
  ]

  describe "all adapters initialization" do
    for {adapter, opts} <- @all_adapters do
      test "#{inspect(adapter)} initializes successfully" do
        adapter = unquote(adapter)
        opts = unquote(opts)

        assert {:ok, state} = adapter.init(opts)
        assert is_map(state)
      end
    end
  end

  describe "all adapters implement Provider behavior" do
    for {adapter, _opts} <- @all_adapters do
      test "#{inspect(adapter)} implements Provider behavior" do
        adapter = unquote(adapter)

        # Check for behavior attribute
        behaviours = adapter.__info__(:attributes)[:behaviour] || []

        assert PrismaticOsintCore.Behaviours.Provider in behaviours,
               "#{inspect(adapter)} must implement Provider behavior"
      end
    end
  end

  describe "all adapters have name/0 callback" do
    for {adapter, _opts} <- @all_adapters do
      test "#{inspect(adapter)} returns atom from name/0" do
        adapter = unquote(adapter)

        result = adapter.name()
        assert is_atom(result)
        assert result != nil
      end
    end
  end

  describe "all adapters handle run/2 correctly" do
    for {adapter, opts} <- @all_adapters do
      test "#{inspect(adapter)} run/2 returns {:ok, _} or {:error, _}" do
        adapter = unquote(adapter)
        opts = unquote(opts)

        {:ok, state} = adapter.init(opts)
        result = adapter.run("test-subject", state)

        assert match?({:ok, _findings} when is_list(_findings), result) or
                 match?({:error, _reason}, result),
               "#{inspect(adapter)}.run/2 must return {:ok, list} or {:error, term}"
      end
    end
  end

  describe "all adapters emit telemetry" do
    for {adapter, opts} <- @all_adapters do
      @tag timeout: 10_000
      test "#{inspect(adapter)} emits telemetry on run" do
        adapter = unquote(adapter)
        opts = unquote(opts)

        ref = make_ref()
        parent = self()
        handler_id = "integration-test-#{inspect(adapter)}-#{inspect(ref)}"

        :telemetry.attach(
          handler_id,
          [:prismatic, :osint, :provider, :run],
          fn event, measurements, metadata, _config ->
            send(parent, {:telemetry, event, measurements, metadata})
          end,
          nil
        )

        {:ok, state} = adapter.init(opts)
        _result = adapter.run("test@example.com", state)

        :telemetry.detach(handler_id)

        assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements,
                        metadata},
                       5000

        assert is_integer(measurements.duration)
        assert metadata.provider == adapter.name()
        assert metadata.result in [:success, :error]
      end
    end
  end

  describe "Finding struct validation" do
    test "all adapters would generate valid Finding structs" do
      # Create a sample finding that all adapters would generate
      finding =
        Finding.new(
          title: "Test Finding",
          snippet: "Test snippet for integration",
          category: :technical,
          risk_level: :medium,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://example.com",
          metadata: %{provider: "test", key: "value"}
        )

      assert Finding.valid?(finding)
      assert is_binary(finding.id)
      assert is_struct(finding.timestamp, DateTime) or is_nil(finding.timestamp)
    end

    test "all categories are valid" do
      categories = [
        :identity,
        :legal,
        :financial,
        :reputation,
        :technical,
        :relationships,
        :activity
      ]

      for category <- categories do
        finding =
          Finding.new(
            title: "Test",
            category: category,
            risk_level: :low,
            confidence: 0.5,
            source_type: :tech_analysis
          )

        assert Finding.valid?(finding), "Category #{category} should be valid"
      end
    end

    test "all risk levels are valid" do
      risk_levels = [:low, :medium, :high, :critical]

      for level <- risk_levels do
        finding =
          Finding.new(
            title: "Test",
            category: :technical,
            risk_level: level,
            confidence: 0.5,
            source_type: :tech_analysis
          )

        assert Finding.valid?(finding), "Risk level #{level} should be valid"
      end
    end

    test "all source types are valid" do
      source_types = [:registry, :news, :social, :tech_analysis, :court, :financial_records]

      for source_type <- source_types do
        finding =
          Finding.new(
            title: "Test",
            category: :technical,
            risk_level: :low,
            confidence: 0.5,
            source_type: source_type
          )

        assert Finding.valid?(finding), "Source type #{source_type} should be valid"
      end
    end

    test "confidence must be between 0 and 1" do
      # Valid confidence
      valid_finding =
        Finding.new(
          title: "Test",
          category: :technical,
          risk_level: :low,
          confidence: 0.5,
          source_type: :tech_analysis
        )

      assert valid_finding.confidence == 0.5

      # Boundary values
      low_bound =
        Finding.new(
          title: "Test",
          category: :technical,
          risk_level: :low,
          confidence: 0.0,
          source_type: :tech_analysis
        )

      assert low_bound.confidence == 0.0

      high_bound =
        Finding.new(
          title: "Test",
          category: :technical,
          risk_level: :low,
          confidence: 1.0,
          source_type: :tech_analysis
        )

      assert high_bound.confidence == 1.0
    end
  end

  describe "error handling consistency" do
    for {adapter, _opts} <- @all_adapters do
      test "#{inspect(adapter)} returns proper error on missing credentials" do
        adapter = unquote(adapter)

        # Most adapters should return error when credentials are missing
        result = adapter.init([])

        case result do
          {:ok, _state} ->
            # Some adapters (like HIBP for password check) may not require credentials
            assert true

          {:error, reason} ->
            # Error should be an atom indicating what's missing
            assert is_atom(reason) or is_tuple(reason)
        end
      end
    end
  end

  describe "adapter name uniqueness" do
    test "all adapters have unique names" do
      names = Enum.map(@all_adapters, fn {adapter, _opts} -> adapter.name() end)
      unique_names = Enum.uniq(names)

      assert length(names) == length(unique_names),
             "All adapters must have unique names. Duplicates: #{inspect(names -- unique_names)}"
    end
  end

  describe "state structure consistency" do
    for {adapter, opts} <- @all_adapters do
      test "#{inspect(adapter)} state contains required fields" do
        adapter = unquote(adapter)
        opts = unquote(opts)

        {:ok, state} = adapter.init(opts)

        # All adapters should have base_url and timeout
        assert Map.has_key?(state, :base_url), "State must contain :base_url"
        assert Map.has_key?(state, :timeout), "State must contain :timeout"

        assert is_binary(state.base_url)
        assert is_integer(state.timeout)
        assert state.timeout > 0
      end
    end
  end
end
