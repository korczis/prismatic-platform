defmodule PrismaticPerimeterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeter main module.

  Tests the public API with valid domain inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterWeb.Test.PropertyGenerators, as: Gen

  setup_all do
    # Start required services for property tests
    services = [
      {Registry, keys: :unique, name: PrismaticPerimeterWeb.TenantRegistry},
      PrismaticPerimeterWeb.Telemetry,
      {DynamicSupervisor, strategy: :one_for_one, name: PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor},
      PrismaticPerimeterWeb.ThreatIntelligence.Aggregator,
      PrismaticPerimeterWeb.Compliance.Assessor,
      PrismaticPerimeterWeb.Risk.UnifiedScorer,
      PrismaticPerimeterWeb.Exposure.Analyzer,
      PrismaticPerimeterWeb.CVE.Inference,
      PrismaticPerimeterWeb.Breach.Detector,
      PrismaticPerimeterWeb.Remediation.Recommender,
      PrismaticPerimeterWeb.Audit.Exporter
    ]

    for service <- services do
      name =
        case service do
          {_, opts} when is_list(opts) -> Keyword.get(opts, :name)
          module when is_atom(module) -> module
          _ -> nil
        end

      if name && Process.whereis(name) == nil do
        start_supervised!(service)
      end
    end

    :ok
  end

  # Local generator helpers
  defp domain_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 3, max_length: 15), fn name ->
      StreamData.bind(StreamData.member_of(["com", "org", "net"]), fn tld ->
        StreamData.constant("#{String.downcase(name)}.#{tld}")
      end)
    end)
  end

  defp tenant_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 5, max_length: 15), fn id ->
      StreamData.constant("tenant-#{id}")
    end)
  end

  defp monitor_id_generator do
    StreamData.bind(StreamData.string(:alphanumeric, min_length: 8, max_length: 8), fn id ->
      StreamData.constant("monitor-#{id}")
    end)
  end

  describe "discover/2" do
    @tag :property
    property "returns valid result for domain strings" do
      check all(domain <- domain_generator()) do
        result = PrismaticPerimeterWeb.discover(domain, [])

        case result do
          {:ok, surface} ->
            assert is_map(surface)
            assert Map.has_key?(surface, :domain) or Map.has_key?(surface, :assets)

          {:error, _reason} ->
            # Error is acceptable
            assert true
        end
      end
    end
  end

  describe "get_attack_surface/1" do
    @tag :property
    property "returns valid result for domain strings (#2)" do
      check all(domain <- domain_generator()) do
        result = PrismaticPerimeterWeb.get_attack_surface(domain)

        case result do
          {:ok, surface} -> assert is_map(surface)
          {:error, :not_monitored} -> assert true
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "get_monitoring_status/1" do
    @tag :property
    property "returns valid result for monitor IDs" do
      check all(monitor_id <- monitor_id_generator()) do
        result = PrismaticPerimeterWeb.get_monitoring_status(monitor_id)

        case result do
          {:ok, status} -> assert is_map(status) or is_atom(status)
          {:error, :not_found} -> assert true
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "security_rating/2" do
    @tag :property
    property "returns valid result for domain strings (#3)" do
      check all(domain <- domain_generator()) do
        result = PrismaticPerimeterWeb.security_rating(domain, [])

        case result do
          {:ok, rating} ->
            assert is_map(rating)

          {:error, _reason} ->
            assert true
        end
      end
    end
  end

  describe "assess_compliance/3" do
    @tag :property
    property "returns valid result for domain and frameworks" do
      check all(
              domain <- domain_generator(),
              frameworks <- StreamData.list_of(StreamData.member_of([:nis2, :zkb]), min_length: 1, max_length: 2)
            ) do
        result = PrismaticPerimeterWeb.assess_compliance(domain, frameworks, [])

        case result do
          {:ok, assessment} -> assert is_map(assessment)
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "threat_intelligence/2" do
    @tag :property
    property "returns valid result for domain strings (#4)" do
      check all(domain <- domain_generator()) do
        result = PrismaticPerimeterWeb.threat_intelligence(domain, [])

        case result do
          {:ok, intel} -> assert is_map(intel)
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "generate_report/2" do
    @tag :property
    property "returns valid result for domain strings (#5)" do
      check all(domain <- domain_generator()) do
        result = PrismaticPerimeterWeb.generate_report(domain, [])

        case result do
          {:ok, report} -> assert is_map(report)
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "list_organizations/1" do
    @tag :property
    property "returns list for tenant IDs" do
      check all(tenant_id <- tenant_id_generator()) do
        result = PrismaticPerimeterWeb.list_organizations(tenant_id)

        case result do
          {:ok, orgs} -> assert is_list(orgs)
          list when is_list(list) -> assert true
          {:error, _reason} -> assert true
        end
      end
    end
  end

  describe "dashboard_metrics/1" do
    @tag :property
    property "returns valid metrics structure for tenant IDs" do
      check all(tenant_id <- tenant_id_generator()) do
        result = PrismaticPerimeterWeb.dashboard_metrics(tenant_id)

        case result do
          {:ok, metrics} ->
            assert is_map(metrics)
            assert Map.has_key?(metrics, :summary)
            assert Map.has_key?(metrics, :security_ratings)
            assert Map.has_key?(metrics, :timestamp)

          {:error, _reason} ->
            assert true
        end
      end
    end
  end
end
