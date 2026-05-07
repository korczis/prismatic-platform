defmodule PrismaticApi.ImplementationStatusTest do
  @moduledoc """
  Tests for PrismaticApi.ImplementationStatus module.

  Validates endpoint implementation status tracking, Registry integration,
  and the fix for the default-blocks-all-dispatch bug.

  REGRESSION TEST: Previously, check_endpoint/2 returned :not_implemented
  for ALL endpoints not in its hardcoded list, blocking auto-discovered
  facade module functions from being dispatched.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Discovery.Registry
  alias PrismaticApi.ImplementationStatus

  # ============================================================================
  # check_endpoint/2
  # ============================================================================

  describe "check_endpoint/2 - health and metadata endpoints" do
    test "dispatch/health is implemented" do
      assert :implemented == ImplementationStatus.check_endpoint("dispatch", "health")
    end

    test "dispatch/list_endpoints is implemented" do
      assert :implemented == ImplementationStatus.check_endpoint("dispatch", "list_endpoints")
    end

    test "endpoints/* is implemented" do
      assert :implemented == ImplementationStatus.check_endpoint("endpoints", "anything")
    end

    test "health/* is implemented" do
      assert :implemented == ImplementationStatus.check_endpoint("health", "check")
    end
  end

  describe "check_endpoint/2 - perimeter endpoints are implemented" do
    @perimeter_actions [
      "discover",
      "security_rating",
      "assess_risk",
      "assess_compliance",
      "start_monitoring",
      "stop_monitoring",
      "get_attack_surface",
      "discover_certificates",
      "analyze_certificate",
      "certificate_timeline",
      "discover_certificate_subdomains",
      "threat_intelligence",
      "generate_report",
      "dashboard_metrics",
      "nis2_compliance",
      "zkb_compliance",
      "create_tenant",
      "list_organizations",
      "add_organization"
    ]

    test "all known perimeter actions return :implemented" do
      for action <- @perimeter_actions do
        assert :implemented == ImplementationStatus.check_endpoint("perimeter", action),
               "Expected :implemented for perimeter/#{action}"
      end
    end
  end

  describe "check_endpoint/2 - default pass-through (REGRESSION)" do
    test "returns :implemented for unknown endpoint (lets dispatch handle 404)" do
      # REGRESSION: Previously the default case returned :not_implemented for ALL
      # endpoints not in the hardcoded list, blocking auto-discovered facade
      # module functions with 501. Now unknown endpoints pass through as
      # :implemented so the dispatch flow can return proper 404 via Registry lookup
      # or execute the function if it exists in the Registry.
      assert :implemented ==
               ImplementationStatus.check_endpoint(
                 "nonexistent_totally_fake_app_xyz",
                 "nonexistent_action_abc"
               )
    end

    test "returns :implemented for auto-discovered endpoint in Registry" do
      endpoints = Registry.all_endpoints()

      # Find any endpoint that is :implemented
      discoverable =
        Enum.find(endpoints, fn ep ->
          ImplementationStatus.check_endpoint(ep.app_name, ep.action_name) == :implemented
        end)

      if discoverable do
        assert :implemented ==
                 ImplementationStatus.check_endpoint(
                   discoverable.app_name,
                   discoverable.action_name
                 )
      end
    end

    test "auto-discovered endpoints are not blocked by default case" do
      # This is the core regression test: ensure that endpoints discovered
      # by the Scanner/Registry are treated as :implemented
      endpoints = Registry.all_endpoints()

      for ep <- endpoints do
        status = ImplementationStatus.check_endpoint(ep.app_name, ep.action_name)

        assert status == :implemented,
               "Expected :implemented for #{ep.app_name}/#{ep.action_name}, got #{inspect(status)}"
      end
    end
  end

  # ============================================================================
  # get_implementation_details/2
  # ============================================================================

  describe "get_implementation_details/2" do
    test "returns available: true for implemented endpoints" do
      details = ImplementationStatus.get_implementation_details("dispatch", "health")

      assert details.status == :implemented
      assert details.available == true
      assert is_binary(details.message)
    end

    test "returns available: true for implemented perimeter endpoints" do
      details = ImplementationStatus.get_implementation_details("perimeter", "discover")

      assert details.status == :implemented
      assert details.available == true
      assert is_binary(details.message)
    end

    test "perimeter discover is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "discover")

      assert details.status == :implemented
      assert details.available == true
    end

    test "perimeter security_rating is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "security_rating")

      assert details.status == :implemented
      assert details.available == true
    end

    test "perimeter start_monitoring is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "start_monitoring")

      assert details.status == :implemented
      assert details.available == true
    end

    test "unknown endpoint passes through as implemented" do
      details =
        ImplementationStatus.get_implementation_details(
          "nonexistent_app_xyz",
          "nonexistent_action"
        )

      # Unknown endpoints are treated as :implemented so the dispatch
      # flow handles them (Registry returns 404 if not found)
      assert details.status == :implemented
      assert details.available == true
    end

    test "perimeter discover is implemented and has no alternatives" do
      details = ImplementationStatus.get_implementation_details("perimeter", "discover")

      assert details.status == :implemented
      refute Map.has_key?(details, :alternatives)
    end

    test "perimeter security_rating is implemented and has no alternatives" do
      details = ImplementationStatus.get_implementation_details("perimeter", "security_rating")

      assert details.status == :implemented
      refute Map.has_key?(details, :alternatives)
    end

    test "unknown endpoint treated as implemented has no alternatives field" do
      details =
        ImplementationStatus.get_implementation_details(
          "nonexistent_app_xyz",
          "nonexistent_action"
        )

      # Implemented endpoints don't have alternatives field
      assert details.status == :implemented
      refute Map.has_key?(details, :alternatives)
    end
  end

  # ============================================================================
  # list_by_status/0
  # ============================================================================

  describe "list_by_status/0" do
    test "returns map with expected keys" do
      result = ImplementationStatus.list_by_status()

      assert is_map(result)
      assert Map.has_key?(result, :implemented)
      assert Map.has_key?(result, :partial)
      assert Map.has_key?(result, :not_implemented)
      assert Map.has_key?(result, :statistics)
    end

    test "implemented always includes health endpoints" do
      result = ImplementationStatus.list_by_status()

      assert "dispatch/health" in result.implemented
      assert "dispatch/list_endpoints" in result.implemented
    end

    test "statistics has required fields" do
      result = ImplementationStatus.list_by_status()
      stats = result.statistics

      assert is_integer(stats.total)
      assert is_integer(stats.implemented)
      assert is_integer(stats.partial)
      assert is_integer(stats.not_implemented)
      assert is_float(stats.completion_percentage)
    end

    test "statistics total equals sum of statuses" do
      result = ImplementationStatus.list_by_status()
      stats = result.statistics

      assert stats.total == stats.implemented + stats.partial + stats.not_implemented
    end

    test "list counts match statistics" do
      result = ImplementationStatus.list_by_status()

      assert length(result.implemented) == result.statistics.implemented
      assert length(result.not_implemented) == result.statistics.not_implemented
    end

    test "partial is always empty (Phase 1)" do
      result = ImplementationStatus.list_by_status()

      assert result.partial == []
      assert result.statistics.partial == 0
    end

    test "implemented and not_implemented lists are sorted" do
      result = ImplementationStatus.list_by_status()

      assert result.implemented == Enum.sort(result.implemented)
      assert result.not_implemented == Enum.sort(result.not_implemented)
    end

    test "no duplicates in implemented list" do
      result = ImplementationStatus.list_by_status()

      assert length(result.implemented) == length(Enum.uniq(result.implemented))
    end
  end

  # ============================================================================
  # Not-implemented message variations
  # ============================================================================

  describe "implemented endpoint messages" do
    test "perimeter discover is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "discover")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter get_attack_surface is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "get_attack_surface")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter security_rating is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "security_rating")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter assess_compliance is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "assess_compliance")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter start_monitoring is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "start_monitoring")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter threat_intelligence is implemented" do
      details =
        ImplementationStatus.get_implementation_details("perimeter", "threat_intelligence")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter nis2_compliance is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "nis2_compliance")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter zkb_compliance is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "zkb_compliance")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter assess_risk is implemented" do
      details = ImplementationStatus.get_implementation_details("perimeter", "assess_risk")

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end

    test "perimeter unknown action passes through as implemented" do
      details =
        ImplementationStatus.get_implementation_details("perimeter", "unknown_perimeter_action")

      assert details.status == :implemented
    end

    test "completely unknown endpoint is treated as implemented" do
      details =
        ImplementationStatus.get_implementation_details(
          "nonexistent_app_xyz",
          "nonexistent_action"
        )

      assert details.status == :implemented
      assert String.contains?(details.message, "implemented")
    end
  end
end
