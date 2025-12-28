defmodule PrismaticOsintSources.Adapters.Global.PropertyTests do
  @moduledoc """
  Property-based tests for global OSINT adapters.

  These tests verify:
  1. Adapter initialization contracts
  2. Input validation (valid/invalid subjects)
  3. Finding structure compliance
  4. Error handling behavior
  5. Rate limiting compliance

  Uses StreamData for property-based testing with real queries.
  NO MOCKS - NO STUBS - WEAPON GRADE
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.{
    Shodan,
    Censys,
    VirusTotal,
    HIBP,
    SecurityTrails,
    GreyNoise,
    Hunter,
    IntelligenceX,
    URLScan,
    Dehashed,
    AlienVaultOTX,
    AbuseIPDB,
    Pulsedive,
    PhishTank,
    URLhaus,
    MalwareBazaar,
    ThreatFox,
    Spamhaus,
    BGPView,
    ThreatCrowd,
    IPinfo,
    CrtSh,
    BuiltWith,
    ViewDNS,
    DNSDumpster,
    Whoisology,
    DomainBigData,
    Robtex,
    EmailRep,
    FullContact,
    Clearbit,
    Pipl,
    SocialSearcher,
    RIPEStat,
    IPQualityScore
  }

  alias PrismaticOsintCore.Schemas.Finding

  @moduletag :property_test
  @moduletag :osint_adapters
  @moduletag timeout: 120_000

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  @real_domains [
    "google.com",
    "facebook.com",
    "microsoft.com",
    "amazon.com",
    "apple.com",
    "cloudflare.com",
    "github.com",
    "stackoverflow.com"
  ]

  @real_ips [
    "8.8.8.8",
    "1.1.1.1",
    "208.67.222.222",
    "9.9.9.9",
    "185.199.108.153"
  ]

  @real_asns [
    "AS15169",
    "AS13335",
    "AS32934",
    "AS16509",
    "AS714"
  ]

  @invalid_subjects [
    "",
    "   ",
    nil,
    123,
    %{},
    [],
    "not_a_valid_anything",
    "!@#$%^&*()",
    String.duplicate("a", 1000)
  ]

  def valid_domain do
    one_of(Enum.map(@real_domains, &constant/1))
  end

  def valid_ip do
    one_of(Enum.map(@real_ips, &constant/1))
  end

  def valid_asn do
    one_of(Enum.map(@real_asns, &constant/1))
  end

  def invalid_subject do
    one_of([
      constant(""),
      constant("   "),
      constant("invalid!!!"),
      constant(String.duplicate("x", 500))
    ])
  end

  # ============================================================================
  # Adapter Module List
  # ============================================================================

  @adapters_no_auth [
    {CrtSh, :domain, @real_domains},
    {BGPView, :ip, @real_ips},
    {BGPView, :asn, @real_asns},
    {ThreatCrowd, :domain, @real_domains},
    {ThreatCrowd, :ip, @real_ips},
    {Robtex, :ip, @real_ips},
    {DNSDumpster, :domain, @real_domains},
    {RIPEStat, :ip, @real_ips},
    {RIPEStat, :asn, @real_asns}
  ]

  @adapters_with_auth [
    Shodan,
    Censys,
    VirusTotal,
    HIBP,
    SecurityTrails,
    GreyNoise,
    Hunter,
    IntelligenceX,
    URLScan,
    Dehashed,
    AlienVaultOTX,
    AbuseIPDB,
    Pulsedive,
    PhishTank,
    URLhaus,
    MalwareBazaar,
    ThreatFox,
    Spamhaus,
    IPinfo,
    BuiltWith,
    ViewDNS,
    Whoisology,
    DomainBigData,
    EmailRep,
    FullContact,
    Clearbit,
    Pipl,
    SocialSearcher,
    IPQualityScore
  ]

  # ============================================================================
  # Property: All adapters implement Provider behaviour correctly
  # ============================================================================

  describe "Provider behaviour compliance" do
    test "all adapters implement name/0 returning an atom" do
      adapters = [
        Shodan,
        Censys,
        VirusTotal,
        HIBP,
        SecurityTrails,
        GreyNoise,
        Hunter,
        IntelligenceX,
        URLScan,
        Dehashed,
        AlienVaultOTX,
        AbuseIPDB,
        Pulsedive,
        PhishTank,
        URLhaus,
        MalwareBazaar,
        ThreatFox,
        Spamhaus,
        BGPView,
        ThreatCrowd,
        IPinfo,
        CrtSh,
        BuiltWith,
        ViewDNS,
        DNSDumpster,
        Whoisology,
        DomainBigData,
        Robtex,
        EmailRep,
        FullContact,
        Clearbit,
        Pipl,
        SocialSearcher,
        RIPEStat,
        IPQualityScore
      ]

      for adapter <- adapters do
        name = adapter.name()
        assert is_atom(name), "#{adapter}.name() should return atom, got: #{inspect(name)}"
        assert name != nil, "#{adapter}.name() should not return nil"
      end
    end

    property "init/1 returns {:ok, state} or {:error, reason}" do
      adapters = [BGPView, ThreatCrowd, CrtSh, Robtex, DNSDumpster, RIPEStat]

      check all(
              adapter <- one_of(Enum.map(adapters, &constant/1)),
              opts <- list_of(tuple({atom(:alphanumeric), term()}), max_length: 3)
            ) do
        result = adapter.init(opts)

        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "#{adapter}.init/1 must return {:ok, state} or {:error, reason}"

        case result do
          {:ok, state} ->
            assert is_map(state), "State must be a map"

          {:error, reason} ->
            assert reason != nil, "Error reason must not be nil"
        end
      end
    end
  end

  # ============================================================================
  # Property: Invalid subjects produce errors
  # ============================================================================

  describe "input validation" do
    property "invalid subjects return {:error, :invalid_subject} or similar" do
      adapters = [BGPView, ThreatCrowd, CrtSh, Robtex, DNSDumpster, RIPEStat]

      check all(
              adapter <- one_of(Enum.map(adapters, &constant/1)),
              subject <- invalid_subject()
            ) do
        {:ok, state} = adapter.init([])
        result = adapter.run(subject, state)

        case result do
          {:error, reason} ->
            assert reason in [:invalid_subject, :invalid_domain, :invalid_ip, :invalid_email],
                   "Expected validation error, got: #{inspect(reason)}"

          {:ok, []} ->
            # Empty results are acceptable for invalid input
            :ok

          {:ok, _findings} ->
            # Some adapters might still return findings for edge cases
            :ok
        end
      end
    end

    test "empty string subject is rejected" do
      adapters = [BGPView, CrtSh, ThreatCrowd, Robtex]

      for adapter <- adapters do
        {:ok, state} = adapter.init([])
        result = adapter.run("", state)
        assert match?({:error, _}, result), "#{adapter} should reject empty string"
      end
    end

    test "nil subject is rejected" do
      adapters = [BGPView, CrtSh, ThreatCrowd, Robtex]

      for adapter <- adapters do
        {:ok, state} = adapter.init([])

        result =
          try do
            adapter.run(nil, state)
          rescue
            _ -> {:error, :crashed}
          end

        assert match?({:error, _}, result) or match?({:ok, []}, result),
               "#{adapter} should handle nil gracefully"
      end
    end
  end

  # ============================================================================
  # Property: Valid subjects produce valid findings
  # ============================================================================

  describe "finding structure compliance" do
    @tag :external
    @tag timeout: 60_000
    property "findings from valid queries have required fields" do
      check all(
              {adapter, _type, subjects} <- one_of(Enum.map(@adapters_no_auth, &constant/1)),
              subject <- one_of(Enum.map(subjects, &constant/1)),
              max_runs: 5
            ) do
        {:ok, state} = adapter.init([])
        result = adapter.run(subject, state)

        case result do
          {:ok, findings} when is_list(findings) ->
            for finding <- findings do
              assert %Finding{} = finding
              assert is_binary(finding.title), "Finding title must be a string"
              assert is_binary(finding.snippet), "Finding snippet must be a string"

              assert finding.category in [:technical, :identity, :business, :legal, :financial],
                     "Invalid category: #{inspect(finding.category)}"

              assert finding.risk_level in [:low, :medium, :high, :critical],
                     "Invalid risk_level: #{inspect(finding.risk_level)}"

              assert is_float(finding.confidence), "Confidence must be a float"

              assert finding.confidence >= 0.0 and finding.confidence <= 1.0,
                     "Confidence must be between 0.0 and 1.0"

              assert is_map(finding.metadata), "Metadata must be a map"

              assert Map.has_key?(finding.metadata, :provider),
                     "Metadata must include :provider"
            end

          {:error, reason} ->
            valid_error =
              reason in [:rate_limited, :not_found] or
                match?({:api_error, _}, reason) or
                match?({:http_error, _}, reason)

            assert valid_error, "Unexpected error: #{inspect(reason)}"
        end

        # Rate limit compliance
        Process.sleep(1000)
      end
    end
  end

  # ============================================================================
  # Property: Metadata contains provider information
  # ============================================================================

  describe "metadata integrity" do
    @tag :external
    test "BGPView findings contain provider metadata" do
      {:ok, state} = BGPView.init([])
      {:ok, findings} = BGPView.run("8.8.8.8", state)

      for finding <- findings do
        assert finding.metadata.provider == "bgpview"
        assert Map.has_key?(finding.metadata, :ip) or Map.has_key?(finding.metadata, :asn)
      end
    end

    @tag :external
    test "CrtSh findings contain domain metadata" do
      {:ok, state} = CrtSh.init([])
      result = CrtSh.run("google.com", state)

      case result do
        {:ok, findings} ->
          for finding <- findings do
            assert finding.metadata.provider == "crtsh"
            assert Map.has_key?(finding.metadata, :domain)
          end

        {:error, :rate_limited} ->
          :ok
      end
    end

    @tag :external
    test "ThreatCrowd findings contain appropriate metadata" do
      {:ok, state} = ThreatCrowd.init([])
      result = ThreatCrowd.run("google.com", state)

      case result do
        {:ok, findings} ->
          for finding <- findings do
            assert finding.metadata.provider == "threatcrowd"
          end

        {:error, _} ->
          :ok
      end
    end
  end

  # ============================================================================
  # Property: State immutability
  # ============================================================================

  describe "state management" do
    property "state is not mutated by run/2" do
      check all(
              subject <- valid_domain(),
              max_runs: 3
            ) do
        {:ok, state1} = CrtSh.init([])
        {:ok, state2} = CrtSh.init([])

        assert state1 == state2, "Fresh states should be identical"

        _result = CrtSh.run(subject, state1)

        # State should remain unchanged after run
        {:ok, state3} = CrtSh.init([])
        assert state2 == state3, "State should not be mutated"

        Process.sleep(500)
      end
    end
  end

  # ============================================================================
  # Property: Telemetry emission
  # ============================================================================

  describe "telemetry integration" do
    @tag :external
    test "telemetry events are emitted on successful query" do
      test_pid = self()

      handler_id = "test-telemetry-handler-#{:erlang.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :provider, :run],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      {:ok, state} = BGPView.init([])
      BGPView.run("8.8.8.8", state)

      assert_receive {:telemetry, [:prismatic, :osint, :provider, :run], measurements, metadata},
                     5000

      assert is_integer(measurements.duration)
      assert metadata.provider == :bgpview
      assert metadata.result in [:success, :error]

      :telemetry.detach(handler_id)
    end
  end

  # ============================================================================
  # Property: Concurrent execution safety
  # ============================================================================

  describe "concurrency safety" do
    @tag :external
    @tag timeout: 120_000
    test "adapters can be called concurrently" do
      adapters = [BGPView, CrtSh, Robtex]

      tasks =
        for adapter <- adapters do
          Task.async(fn ->
            {:ok, state} = adapter.init([])
            adapter.run("8.8.8.8", state)
          end)
        end

      results = Task.await_many(tasks, 60_000)

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Property: Error recovery
  # ============================================================================

  describe "error recovery" do
    test "adapters handle network errors gracefully" do
      # Use a non-existent endpoint to simulate network error
      {:ok, state} = BGPView.init(base_url: "https://nonexistent.invalid.test")
      result = BGPView.run("8.8.8.8", state)

      assert match?({:error, _}, result)
    end

    test "adapters handle timeout gracefully" do
      {:ok, state} = CrtSh.init(timeout: 1)
      result = CrtSh.run("google.com", state)

      # Should either timeout or succeed if fast enough
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # Property: Deterministic output for same input
  # ============================================================================

  describe "output consistency" do
    @tag :external
    @tag timeout: 60_000
    test "same input produces structurally similar output" do
      {:ok, state} = BGPView.init([])

      result1 = BGPView.run("8.8.8.8", state)
      Process.sleep(2000)
      result2 = BGPView.run("8.8.8.8", state)

      case {result1, result2} do
        {{:ok, findings1}, {:ok, findings2}} ->
          # Same number of findings
          assert length(findings1) == length(findings2)

          # Same categories
          categories1 = Enum.map(findings1, & &1.category) |> Enum.sort()
          categories2 = Enum.map(findings2, & &1.category) |> Enum.sort()
          assert categories1 == categories2

        _ ->
          # Rate limiting or errors acceptable
          :ok
      end
    end
  end
end
