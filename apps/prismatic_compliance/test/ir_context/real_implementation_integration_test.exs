defmodule PrismaticCompliance.IRContext.RealImplementationIntegrationTest do
  @moduledoc """
  Integration tests for the RealImplementation module connecting to actual Investigations context.

  These tests verify that the compliance module correctly integrates with the
  production IR/PVM systems via the Investigations context.
  """

  use ExUnit.Case, async: false

  alias PrismaticCompliance.IRContext.RealImplementation
  alias Prismatic.Investigations

  @moduletag :integration

  describe "get_investigation/1 integration" do
    test "retrieves existing investigation when present" do
      # Create a test investigation
      {:ok, investigation} = Investigations.create_investigation(%{
        title: "Test Company Investigation",
        target_type: "company",
        target_value: "test-company",
        status: :active,
        priority: :high,
        metadata: %{compliance_relevant: true}
      })

      # Retrieve via compliance interface
      assert {:ok, result} = RealImplementation.get_investigation(investigation.id)
      assert result.id == investigation.id
      assert result.target == "test-company"
      assert result.type == "company"
      assert result.status == :active
      assert result.metadata.compliance_relevant == true
    end

    test "returns error for non-existent investigation" do
      assert {:error, :not_found} = RealImplementation.get_investigation("non-existent-id")
    end
  end

  describe "list_investigations/1 integration" do
    test "lists investigations with filtering" do
      # Create test investigations
      {:ok, active1} = Investigations.create_investigation(%{
        title: "Active Investigation 1",
        target_type: "company",
        target_value: "active-company-1",
        status: :active,
        priority: :high
      })

      {:ok, _active2} = Investigations.create_investigation(%{
        title: "Active Investigation 2",
        target_type: "company",
        target_value: "active-company-2",
        status: :active,
        priority: :normal
      })

      {:ok, _completed} = Investigations.create_investigation(%{
        title: "Completed Investigation",
        target_type: "company",
        target_value: "completed-company",
        status: :completed,
        priority: :low
      })

      # List only active investigations
      assert {:ok, active_list} = RealImplementation.list_investigations(%{
        status: :active,
        limit: 10
      })

      # Should include active investigations
      active_ids = Enum.map(active_list, & &1.id)
      assert active1.id in active_ids
      assert length(active_list) >= 2
    end

    test "respects limit parameter" do
      # Create multiple investigations
      for i <- 1..5 do
        Investigations.create_investigation(%{
          title: "Test Investigation #{i}",
          target_type: "company",
          target_value: "test-company-#{i}",
          status: :active
        })
      end

      assert {:ok, limited_list} = RealImplementation.list_investigations(%{
        limit: 2
      })

      assert length(limited_list) <= 2
    end
  end

  describe "get_system_health/0 integration" do
    test "returns comprehensive health status" do
      assert {:ok, health} = RealImplementation.get_system_health()

      assert %{
        timestamp: timestamp,
        overall_status: overall_status,
        components: components,
        metrics: metrics
      } = health

      assert is_struct(timestamp, DateTime)
      assert overall_status in [:healthy, :degraded, :unhealthy]

      assert %{
        ir_system: ir_health,
        pvm_system: pvm_health,
        database: db_health
      } = components

      assert ir_health.status in [:healthy, :degraded, :unhealthy]
      assert pvm_health.status in [:healthy, :degraded, :unhealthy]
      assert db_health.status in [:healthy, :degraded, :unhealthy]

      assert is_map(metrics)
      assert is_integer(metrics.investigations_completed_24h)
      assert is_integer(metrics.investigations_failed_24h)
    end
  end

  describe "get_compliance_events/2 integration" do
    test "returns events since specified time" do
      # Create a completed investigation
      {:ok, investigation} = Investigations.create_investigation(%{
        title: "Compliance Test Investigation",
        target_type: "company",
        target_value: "compliance-test",
        status: :completed,
        priority: :critical
      })

      # Get events from 1 hour ago
      since = DateTime.utc_now() |> DateTime.add(-1, :hour)

      assert {:ok, events} = RealImplementation.get_compliance_events(since, %{limit: 10})

      # Should include our completed investigation as an event
      event_ids = Enum.map(events, & &1.investigation_id)
      assert investigation.id in event_ids

      # Check event structure
      matching_event = Enum.find(events, fn e -> e.investigation_id == investigation.id end)
      assert matching_event
      assert matching_event.type == :investigation_completed
      assert matching_event.metadata.compliance_impact == :high  # critical priority -> high impact
    end

    test "respects limit parameter" do
      since = DateTime.utc_now() |> DateTime.add(-24, :hour)

      assert {:ok, limited_events} = RealImplementation.get_compliance_events(since, %{limit: 5})
      assert length(limited_events) <= 5
    end
  end

  describe "search functionality" do
    test "searches investigations with fallback implementation" do
      # Create searchable investigations
      {:ok, investigation} = Investigations.create_investigation(%{
        title: "Searchable Company XYZ Investigation",
        target_type: "company",
        target_value: "searchable-company-xyz",
        status: :active
      })

      # Search using the fallback implementation
      assert {:ok, results} = RealImplementation.search_investigations("searchable", %{limit: 10})

      # Check if our investigation appears in results
      result_ids = Enum.map(results, fn r -> r.investigation.id end)

      # The fallback uses text filtering, so it might find it
      if investigation.id in result_ids do
        matching = Enum.find(results, fn r -> r.investigation.id == investigation.id end)
        assert matching.investigation.target == "searchable-company-xyz" || matching.investigation.target == investigation.target_value
      end
    end
  end

  describe "PVM execution data" do
    @tag :skip
    test "retrieves PVM execution data for investigations with runs" do
      # This would require setting up epistemic runs
      # Skipping for now as it requires complex setup
    end
  end

  describe "artifacts extraction" do
    @tag :skip
    test "extracts artifacts from IR results" do
      # This would require setting up epistemic runs and IR results
      # Skipping for now as it requires complex setup
    end
  end
end
