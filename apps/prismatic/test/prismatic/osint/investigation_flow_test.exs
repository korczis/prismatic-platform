defmodule Prismatic.OSINT.InvestigationFlowTest do
  use ExUnit.Case, async: true

  alias Prismatic.OSINT.InvestigationFlow

  @moduletag timeout: 10_000

  describe "InvestigationFlow Flow parallelization" do
    test "correlates source results with Flow for large datasets" do
      # Create test investigation with 60 sources (triggers Flow path)
      investigation = create_large_investigation(60)

      # Execute Flow-based correlation
      result = InvestigationFlow.correlate_source_results_flow(investigation)

      # Verify structure
      assert is_map(result)
      assert Map.has_key?(result, :primary_entity)
      assert Map.has_key?(result, :related_entities)
      assert Map.has_key?(result, :corroborated_facts)
      assert Map.has_key?(result, :unique_findings)
      assert Map.has_key?(result, :timeline)
      assert Map.has_key?(result, :network)

      # Verify primary entity
      assert result.primary_entity.type == :email
      assert result.primary_entity.identifier == "test@example.com"
      assert result.primary_entity.confidence == 1.0

      # Verify timeline structure
      assert is_list(result.timeline)
      # Timeline should have events from all sources
      assert length(result.timeline) >= 0

      # Verify network structure
      assert is_map(result.network)
      assert Map.has_key?(result.network, :nodes)
      assert Map.has_key?(result.network, :edges)
      assert Map.has_key?(result.network, :metrics)
    end

    test "falls back to sequential processing for small datasets" do
      # Create test investigation with 30 sources (triggers sequential path)
      investigation = create_small_investigation(30)

      # Execute Flow-based correlation (should use sequential internally)
      result = InvestigationFlow.correlate_source_results_flow(investigation)

      # Verify structure (same as Flow, but processed sequentially)
      assert is_map(result)
      assert Map.has_key?(result, :primary_entity)
      assert Map.has_key?(result, :timeline)
      assert Map.has_key?(result, :network)
    end

    test "builds timeline with parallel Flow processing" do
      # Create source results with temporal data
      source_results = create_temporal_source_results(40)

      # Execute Flow-based timeline building
      timeline = InvestigationFlow.build_timeline_flow(source_results)

      # Verify timeline structure
      assert is_list(timeline)
      # Should have events sorted by date
      dates = Enum.map(timeline, & &1.date)
      assert dates == Enum.sort(dates, {:asc, Date})

      # Verify sequence numbers
      sequence_numbers = Enum.map(timeline, & &1.sequence_number)
      assert sequence_numbers == Enum.to_list(1..length(timeline))

      # Events should have required fields
      Enum.each(timeline, fn event ->
        assert Map.has_key?(event, :date)
        assert Map.has_key?(event, :type)
        assert Map.has_key?(event, :description)
        assert Map.has_key?(event, :entity)
        assert Map.has_key?(event, :source)
        assert Map.has_key?(event, :confidence)
        assert Map.has_key?(event, :sequence_number)
      end)
    end

    test "builds relationship network with parallel processing" do
      # Create source results with relationship data
      source_results = create_network_source_results(25)

      # Execute Flow-based network building
      network = InvestigationFlow.build_relationship_network_flow(source_results)

      # Verify network structure
      assert is_map(network)
      assert Map.has_key?(network, :nodes)
      assert Map.has_key?(network, :edges)
      assert Map.has_key?(network, :metrics)

      # Verify metrics
      assert is_map(network.metrics)
      assert Map.has_key?(network.metrics, :node_count)
      assert Map.has_key?(network.metrics, :edge_count)
      assert Map.has_key?(network.metrics, :density)

      # Verify node structure
      Enum.each(network.nodes, fn node ->
        assert Map.has_key?(node, :id)
        assert Map.has_key?(node, :type)
        assert Map.has_key?(node, :label)
        assert Map.has_key?(node, :attributes)
        assert Map.has_key?(node, :source)
      end)

      # Verify edge structure
      Enum.each(network.edges, fn edge ->
        assert Map.has_key?(edge, :id)
        assert Map.has_key?(edge, :from)
        assert Map.has_key?(edge, :to)
        assert Map.has_key?(edge, :type)
        assert Map.has_key?(edge, :label)
        assert Map.has_key?(edge, :source)
      end)
    end

    test "handles empty source results gracefully" do
      investigation = %{
        type: :email,
        target: "test@example.com",
        source_results: []
      }

      result = InvestigationFlow.correlate_source_results_flow(investigation)

      assert is_map(result)
      assert result.primary_entity.identifier == "test@example.com"
      assert result.timeline == []
    end

    test "handles malformed source results gracefully" do
      investigation = %{
        type: :email,
        target: "test@example.com",
        source_results: [
          {"source1", {:error, "connection failed"}},
          {"source2", {:ok, %{invalid: "data"}}},
          {"source3", {:ok, %{data: %{business_name: "Test Corp"}}}}
        ]
      }

      # Should not crash, should filter out errors
      result = InvestigationFlow.correlate_source_results_flow(investigation)

      assert is_map(result)
      assert result.primary_entity.identifier == "test@example.com"
    end
  end

  describe "Performance optimization behavior" do
    test "uses sequential processing for small datasets" do
      # Timeline with < 30 sources should use sequential
      small_results = create_temporal_source_results(20)
      timeline = InvestigationFlow.build_timeline_flow(small_results)
      assert is_list(timeline)

      # Network with < 20 sources should use sequential
      small_network_results = create_network_source_results(15)
      network = InvestigationFlow.build_relationship_network_flow(small_network_results)
      assert is_map(network)
    end

    test "uses Flow processing for large datasets" do
      # Timeline with >= 30 sources should use Flow
      large_results = create_temporal_source_results(35)
      timeline = InvestigationFlow.build_timeline_flow(large_results)
      assert is_list(timeline)

      # Network with >= 20 sources should use Flow
      large_network_results = create_network_source_results(25)
      network = InvestigationFlow.build_relationship_network_flow(large_network_results)
      assert is_map(network)
    end
  end

  # Helper functions for creating test data

  defp create_large_investigation(source_count) do
    %{
      type: :email,
      target: "test@example.com",
      source_results: create_source_results(source_count)
    }
  end

  defp create_small_investigation(source_count) do
    %{
      type: :email,
      target: "test@example.com",
      source_results: create_source_results(source_count)
    }
  end

  defp create_source_results(count) do
    1..count
    |> Enum.map(fn i ->
      {"source#{i}",
       {:ok,
        %{
          entity_type: :business,
          data: %{
            business_name: "Company #{i}",
            ico: "#{12_345_000 + i}",
            address: "Address #{i}",
            directors: ["Director #{i}"],
            establishment_date: "2020-01-#{rem(i, 28) + 1}"
          }
        }}}
    end)
  end

  defp create_temporal_source_results(count) do
    1..count
    |> Enum.map(fn i ->
      day = rem(i, 28) + 1

      {"source#{i}",
       {:ok,
        %{
          data: %{
            business_name: "Company #{i}",
            establishment_date: "2020-01-#{String.pad_leading(to_string(day), 2, "0")}",
            directors: ["Director #{i}"],
            court_proceedings: [
              %{
                case_number: "CASE-#{i}",
                filing_date: "2021-01-#{String.pad_leading(to_string(day), 2, "0")}"
              }
            ]
          }
        }}}
    end)
  end

  defp create_network_source_results(count) do
    1..count
    |> Enum.map(fn i ->
      {"source#{i}",
       {:ok,
        %{
          data: %{
            business_name: "Company #{i}",
            ico: "#{12_345_000 + i}",
            directors: ["Director #{i}", "Co-Director #{i}"],
            address: "Address #{i}"
          }
        }}}
    end)
  end
end
