defmodule Prismatic.Detection.RegistryTest do
  # GenServer requires async: false
  use ExUnit.Case, async: false

  alias Prismatic.Detection.Registry

  setup do
    # Start fresh registry for each test
    {:ok, pid} = Registry.start_link(name: :"registry_#{:erlang.unique_integer()}")
    {:ok, registry: pid}
  end

  describe "source registration" do
    test "registers valid source", %{registry: registry} do
      config = %{
        types: [:email],
        signals: [:threat],
        default_severity: :critical,
        timeout_ms: 5_000,
        rate_limit: {100, :minute},
        enabled: true
      }

      assert :ok = GenServer.call(registry, {:register_source, :test_source, config}, 5_000)

      # Verify source is registered
      sources = GenServer.call(registry, :get_sources, 5_000)
      assert :test_source in sources
    end

    test "validates source configuration", %{registry: _registry} do
      invalid_config = %{
        types: [:invalid_type],
        signals: [:threat],
        default_severity: :critical,
        timeout_ms: 5_000,
        enabled: true
      }

      assert {:error, _reason} = Registry.register_source(:test_source, invalid_config)
    end

    test "requires all mandatory fields", %{registry: _registry} do
      incomplete_config = %{
        types: [:email],
        signals: [:threat]
        # Missing required fields
      }

      assert {:error, _reason} = Registry.register_source(:test_source, incomplete_config)
    end
  end

  describe "default sources" do
    test "includes built-in sources", %{registry: registry} do
      sources = GenServer.call(registry, :get_sources, 5_000)

      assert :haveibeenpwned in sources
      assert :reputation_api in sources
      assert :whois_api in sources
      assert :dns_analyzer in sources
      assert :ip_reputation in sources
      assert :geolocation_api in sources
    end

    test "default sources have valid configuration" do
      defaults = Registry.default_sources()

      for {source_id, config} <- defaults do
        assert is_atom(source_id)
        assert is_map(config)
        assert Map.has_key?(config, :types)
        assert Map.has_key?(config, :signals)
        assert Map.has_key?(config, :default_severity)
        assert Map.has_key?(config, :timeout_ms)
        assert Map.has_key?(config, :enabled)
      end
    end
  end

  describe "source queries" do
    test "gets source configuration", %{registry: registry} do
      {:ok, config} = GenServer.call(registry, {:get_source_config, :haveibeenpwned}, 5_000)

      assert config.types == [:email]
      assert config.signals == [:threat]
      assert config.default_severity == :critical
    end

    test "returns error for non-existent source", %{registry: registry} do
      assert {:error, :not_found} =
               GenServer.call(registry, {:get_source_config, :nonexistent}, 5_000)
    end

    test "gets sources for investigation type", %{registry: registry} do
      email_sources = GenServer.call(registry, {:get_sources_for_type, :email}, 5_000)

      assert :haveibeenpwned in email_sources
      assert :reputation_api in email_sources
    end

    test "gets sources for signal type", %{registry: registry} do
      threat_sources = GenServer.call(registry, {:get_sources_for_signal, :threat}, 5_000)

      assert :haveibeenpwned in threat_sources
      assert :reputation_api in threat_sources
      assert :ip_reputation in threat_sources
    end
  end

  describe "source validation" do
    test "validates source supports investigation type", %{registry: _registry} do
      assert Registry.validate_source_type(:haveibeenpwned, :email) == true
      assert Registry.validate_source_type(:haveibeenpwned, :domain) == false
      assert Registry.validate_source_type(:nonexistent, :email) == false
    end

    test "validates source supports signal type", %{registry: _registry} do
      assert Registry.validate_signal_capability(:haveibeenpwned, :threat) == true
      assert Registry.validate_signal_capability(:haveibeenpwned, :anomaly) == false
      assert Registry.validate_signal_capability(:nonexistent, :threat) == false
    end
  end

  describe "source enable/disable" do
    test "enables source", %{registry: registry} do
      # Disable first
      :ok = GenServer.call(registry, {:update_source_status, :haveibeenpwned, false}, 5_000)

      # Then enable
      :ok = GenServer.call(registry, {:update_source_status, :haveibeenpwned, true}, 5_000)

      {:ok, config} = GenServer.call(registry, {:get_source_config, :haveibeenpwned}, 5_000)
      assert config.enabled == true
    end

    test "disables source", %{registry: registry} do
      :ok = GenServer.call(registry, {:update_source_status, :haveibeenpwned, false}, 5_000)

      {:ok, config} = GenServer.call(registry, {:get_source_config, :haveibeenpwned}, 5_000)
      assert config.enabled == false
    end

    test "gets only enabled sources", %{registry: registry} do
      # Disable one source
      :ok = GenServer.call(registry, {:update_source_status, :haveibeenpwned, false}, 5_000)

      enabled = GenServer.call(registry, :get_enabled_sources, 5_000)

      refute :haveibeenpwned in enabled
      assert :reputation_api in enabled
    end

    test "returns error for non-existent source on enable/disable", %{registry: registry} do
      assert {:error, :not_found} =
               GenServer.call(registry, {:update_source_status, :nonexistent, true}, 5_000)
    end
  end

  describe "source unregistration" do
    test "unregisters source", %{registry: registry} do
      # Register a test source
      config = %{
        types: [:email],
        signals: [:threat],
        default_severity: :high,
        timeout_ms: 3_000,
        enabled: true
      }

      :ok = GenServer.call(registry, {:register_source, :test_source, config}, 5_000)

      # Verify it's registered
      sources_before = GenServer.call(registry, :get_sources, 5_000)
      assert :test_source in sources_before

      # Unregister
      :ok = GenServer.call(registry, {:unregister_source, :test_source}, 5_000)

      # Verify it's gone
      sources_after = GenServer.call(registry, :get_sources, 5_000)
      refute :test_source in sources_after
    end

    test "returns error when unregistering non-existent source", %{registry: registry} do
      assert {:error, :not_found} =
               GenServer.call(registry, {:unregister_source, :nonexistent}, 5_000)
    end
  end

  describe "index rebuild" do
    test "maintains type index after registration", %{registry: registry} do
      config = %{
        types: [:phone],
        signals: [:threat],
        default_severity: :high,
        timeout_ms: 3_000,
        enabled: true
      }

      :ok = GenServer.call(registry, {:register_source, :phone_validator, config}, 5_000)

      phone_sources = GenServer.call(registry, {:get_sources_for_type, :phone}, 5_000)
      assert :phone_validator in phone_sources
    end

    test "maintains signal index after registration", %{registry: registry} do
      config = %{
        types: [:email],
        signals: [:correlation],
        default_severity: :medium,
        timeout_ms: 3_000,
        enabled: true
      }

      :ok = GenServer.call(registry, {:register_source, :correlator, config}, 5_000)

      correlation_sources =
        GenServer.call(registry, {:get_sources_for_signal, :correlation}, 5_000)

      assert :correlator in correlation_sources
    end

    test "updates indexes after unregistration", %{registry: registry} do
      # Email sources before
      email_sources_before = GenServer.call(registry, {:get_sources_for_type, :email}, 5_000)
      assert :haveibeenpwned in email_sources_before

      # Unregister haveibeenpwned
      :ok = GenServer.call(registry, {:unregister_source, :haveibeenpwned}, 5_000)

      # Email sources after
      email_sources_after = GenServer.call(registry, {:get_sources_for_type, :email}, 5_000)
      refute :haveibeenpwned in email_sources_after
    end
  end

  describe "configuration validation" do
    test "rejects invalid investigation types" do
      config = %{
        types: [:invalid_type],
        signals: [:threat],
        default_severity: :high,
        timeout_ms: 3_000,
        enabled: true
      }

      assert {:error, _} = Registry.register_source(:test, config)
    end

    test "rejects invalid signal types" do
      config = %{
        types: [:email],
        signals: [:invalid_signal],
        default_severity: :high,
        timeout_ms: 3_000,
        enabled: true
      }

      assert {:error, _} = Registry.register_source(:test, config)
    end

    test "rejects invalid severity" do
      config = %{
        types: [:email],
        signals: [:threat],
        default_severity: :invalid,
        timeout_ms: 3_000,
        enabled: true
      }

      assert {:error, _} = Registry.register_source(:test, config)
    end

    test "rejects invalid timeout" do
      config = %{
        types: [:email],
        signals: [:threat],
        default_severity: :high,
        timeout_ms: -1000,
        enabled: true
      }

      assert {:error, _} = Registry.register_source(:test, config)
    end

    test "rejects invalid rate limit" do
      config = %{
        types: [:email],
        signals: [:threat],
        default_severity: :high,
        timeout_ms: 3_000,
        rate_limit: {-100, :minute},
        enabled: true
      }

      assert {:error, _} = Registry.register_source(:test, config)
    end

    test "accepts nil rate limit" do
      config = %{
        types: [:email],
        signals: [:threat],
        default_severity: :high,
        timeout_ms: 3_000,
        rate_limit: nil,
        enabled: true
      }

      assert :ok = Registry.register_source(:test, config)
    end

    test "accepts valid rate limit units" do
      for unit <- [:second, :minute, :hour] do
        config = %{
          types: [:email],
          signals: [:threat],
          default_severity: :high,
          timeout_ms: 3_000,
          rate_limit: {100, unit},
          enabled: true
        }

        assert :ok = Registry.register_source(:"test_#{unit}", config)
      end
    end
  end
end
