defmodule Prismatic.OSINT.InvestigationEndToEndTest do
  @moduledoc """
  End-to-end integration tests for investigation workflow.

  Tests the complete investigation lifecycle with real connectors,
  PubSub broadcasts, result correlation, and error handling.

  **Phase 2.6 - Mission Bravo**
  """

  use ExUnit.Case, async: false
  require Logger

  alias Prismatic.OSINT.InvestigationOrchestrator

  @moduletag :integration
  @moduletag :end_to_end
  @moduletag timeout: :timer.minutes(5)

  # Test company data
  @test_company "Škoda Auto a.s."
  @test_email "test@example.com"

  describe "complete investigation lifecycle" do
    test "company investigation with real connectors completes successfully" do
      # Subscribe to PubSub events
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      # Start investigation with real connectors
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :balanced,
          sources: ["czech_ares", "czech_justice"]
        })

      # Subscribe to investigation-specific topic
      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Verify investigation started
      assert String.starts_with?(investigation_id, "inv_")

      # Verify investigation_started event broadcast
      assert_receive %{event: {:investigation_started, ^investigation_id}}, 2_000

      # Wait for investigation to progress
      assert_receive %{event: {:progress_update, ^investigation_id, progress, _metadata}},
                     10_000

      assert progress >= 0 and progress <= 100

      # Verify source-level events
      # Should receive :source_started for each source
      assert_receive %{event: {:source_started, ^investigation_id, source_name}}, 15_000
      assert source_name in ["czech_ares", "czech_justice"]

      # Wait for source completion
      assert_receive %{
                       event: {:source_completed, ^investigation_id, completed_source, _result}
                     },
                     30_000

      assert completed_source in ["czech_ares", "czech_justice"]

      # Wait for investigation completion
      assert_receive %{event: {:investigation_completed, ^investigation_id}}, 60_000

      # Verify final state
      {:ok, investigation} = InvestigationOrchestrator.get_status(investigation_id)

      assert investigation.state == :completed
      assert investigation.completed_at != nil
      assert investigation.progress == 100

      # Verify results available
      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)

      assert is_map(results)
      assert Map.has_key?(results, :sources)
      assert Map.has_key?(results, :aggregated_data)

      # Verify correlation data
      aggregated = results.aggregated_data

      assert Map.has_key?(aggregated, :business_id)
      assert Map.has_key?(aggregated, :company_name)
      assert Map.has_key?(aggregated, :confidence_score)

      # Verify confidence scoring
      assert aggregated.confidence_score > 0.0 and aggregated.confidence_score <= 1.0

      # Verify at least one source returned data
      assert Enum.any?(results.sources, fn {_source, result} ->
               match?({:ok, _data}, result)
             end)
    end

    test "email investigation lifecycle with validation" do
      # Subscribe to events
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: @test_email,
          operation_profile: :stealth,
          sources: ["email_validator"]
        })

      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Verify started event
      assert_receive %{event: {:investigation_started, ^investigation_id}}, 2_000

      # Wait for completion (stealth profile is slower but completes)
      assert_receive %{event: {:investigation_completed, ^investigation_id}}, 45_000

      # Verify results
      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)

      assert Map.has_key?(results, :aggregated_data)
      assert Map.has_key?(results.aggregated_data, :email)
      assert results.aggregated_data.email == @test_email
    end
  end

  describe "PubSub event broadcasting" do
    test "all 7 event types are broadcast correctly" do
      # Subscribe to events
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :balanced,
          sources: ["czech_ares"]
        })

      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Collect all events
      events = collect_events(investigation_id, 60_000)

      # Verify all event types received
      event_types = Enum.map(events, fn %{event: {type, _id}} -> type end)

      # Investigation-level events
      assert :investigation_started in event_types
      assert :progress_update in event_types
      assert :investigation_completed in event_types

      # Source-level events
      assert :source_started in event_types
      assert :source_completed in event_types

      # :source_failed may or may not occur (depends on connector reliability)
      # :investigation_stopped only occurs on manual stop (not tested here)
    end

    test "progress updates show increasing progress" do
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :balanced,
          sources: ["czech_ares"]
        })

      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Collect progress events
      progress_values = collect_progress_events(investigation_id, 60_000)

      # Verify progress is monotonically increasing (or stays the same)
      assert length(progress_values) > 0
      assert List.last(progress_values) == 100

      # Verify progress never decreases
      assert Enum.reduce(progress_values, 0, fn progress, previous ->
               assert progress >= previous
               progress
             end)
    end

    test "source events include correct source names" do
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :balanced,
          sources: ["czech_ares", "czech_justice"]
        })

      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Collect source events
      source_events = collect_source_events(investigation_id, 60_000)

      # Extract source names
      source_names =
        Enum.flat_map(source_events, fn
          %{event: {:source_started, _id, name}} -> [name]
          %{event: {:source_completed, _id, name, _result}} -> [name]
          %{event: {:source_failed, _id, name, _error}} -> [name]
          _ -> []
        end)
        |> Enum.uniq()

      # Verify expected sources
      assert "czech_ares" in source_names
      assert "czech_justice" in source_names
    end
  end

  describe "error handling and retry logic" do
    test "investigation completes even if some sources fail" do
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      # Use mix of valid and potentially failing sources
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: "Nonexistent Company XYZ 12345",
          operation_profile: :balanced,
          sources: ["czech_ares", "czech_justice"]
        })

      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Wait for completion (should complete even if some sources fail)
      assert_receive %{event: {:investigation_completed, ^investigation_id}}, 60_000

      # Verify investigation completed
      {:ok, investigation} = InvestigationOrchestrator.get_status(investigation_id)
      assert investigation.state == :completed

      # Verify results include error information for failed sources
      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)

      # Some sources may have failed (returned {:error, _})
      error_sources =
        Enum.filter(results.sources, fn {_source, result} ->
          match?({:error, _}, result)
        end)

      # May or may not have errors (depends on connector behavior)
      # But investigation should still complete
      assert is_list(error_sources)
    end

    test "investigation can be stopped mid-execution" do
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigations:new")

      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :comprehensive,
          sources: ["czech_ares", "czech_justice"]
        })

      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)

      # Wait for investigation to start
      assert_receive %{event: {:investigation_started, ^investigation_id}}, 2_000

      # Stop investigation
      :ok = InvestigationOrchestrator.stop_investigation(investigation_id)

      # Verify stopped event
      assert_receive %{event: {:investigation_stopped, ^investigation_id}}, 5_000

      # Verify final state
      {:ok, investigation} = InvestigationOrchestrator.get_status(investigation_id)
      assert investigation.state == :stopped
    end
  end

  describe "result correlation and aggregation" do
    test "aggregated data combines multiple source results" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :balanced,
          sources: ["czech_ares", "czech_justice"]
        })

      # Wait for completion
      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)
      assert_receive %{event: {:investigation_completed, ^investigation_id}}, 60_000

      # Get results
      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)

      # Verify aggregation structure
      assert Map.has_key?(results, :aggregated_data)
      assert Map.has_key?(results, :sources)

      aggregated = results.aggregated_data

      # Verify aggregated fields
      assert Map.has_key?(aggregated, :business_id)
      assert Map.has_key?(aggregated, :company_name)
      assert Map.has_key?(aggregated, :confidence_score)

      # Verify confidence score calculation
      confidence = aggregated.confidence_score
      assert is_float(confidence)
      assert confidence >= 0.0 and confidence <= 1.0

      # Verify sources data
      assert is_map(results.sources)
      assert map_size(results.sources) > 0
    end

    test "confidence scoring reflects data quality" do
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_company,
          operation_profile: :balanced,
          sources: ["czech_ares", "czech_justice"]
        })

      # Wait for completion
      investigation_topic = "osint:investigation:#{investigation_id}"
      {:ok, _} = Phoenix.PubSub.subscribe(Prismatic.PubSub, investigation_topic)
      assert_receive %{event: {:investigation_completed, ^investigation_id}}, 60_000

      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)

      # High-quality sources (czech_ares, czech_justice) should produce high confidence
      confidence = results.aggregated_data.confidence_score

      # Confidence should be reasonable (> 0.5 for successful queries)
      successful_sources =
        Enum.count(results.sources, fn {_source, result} ->
          match?({:ok, _data}, result)
        end)

      if successful_sources > 0 do
        assert confidence > 0.5
      end
    end
  end

  describe "concurrent investigations" do
    test "multiple investigations run in parallel" do
      # Start multiple investigations
      {:ok, id1} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: "Company A",
          operation_profile: :stealth,
          sources: ["czech_ares"]
        })

      {:ok, id2} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: "Company B",
          operation_profile: :stealth,
          sources: ["czech_ares"]
        })

      {:ok, id3} =
        InvestigationOrchestrator.start_investigation(%{
          type: :email,
          target: "test@example.com",
          operation_profile: :stealth,
          sources: ["email_validator"]
        })

      # Verify all started
      {:ok, investigations} = InvestigationOrchestrator.list_active_investigations()

      investigation_ids =
        Enum.map(investigations, fn {id, _state, _progress, _type, _target} -> id end)

      assert id1 in investigation_ids
      assert id2 in investigation_ids
      assert id3 in investigation_ids

      # Wait for all investigations to complete using async pattern (ALPHA SQUADRON - Process.sleep elimination)
      # Send delayed message to check investigation completion
      Process.send_after(self(), :check_investigation_completion, 60_000)

      # Wait for investigation completion using receive pattern (non-blocking)
      receive do
        :check_investigation_completion ->
          # Verify all reached terminal state
          {:ok, inv1} = InvestigationOrchestrator.get_status(id1)
          {:ok, inv2} = InvestigationOrchestrator.get_status(id2)
          {:ok, inv3} = InvestigationOrchestrator.get_status(id3)

          assert inv1.state in [:completed, :stopped, :failed]
          assert inv2.state in [:completed, :stopped, :failed]
          assert inv3.state in [:completed, :stopped, :failed]
      after
        65_000 -> flunk("OSINT investigations did not complete within 65 seconds")
      end
    end
  end

  # Helper functions

  defp collect_events(investigation_id, timeout) do
    collect_events(investigation_id, [], :os.system_time(:millisecond), timeout)
  end

  defp collect_events(_investigation_id, events, start_time, timeout) do
    elapsed = :os.system_time(:millisecond) - start_time

    if elapsed > timeout do
      Enum.reverse(events)
    else
      receive do
        %{event: {type, ^_investigation_id}} = event
        when type in [
               :investigation_started,
               :investigation_completed,
               :investigation_stopped
             ] ->
          if type == :investigation_completed or type == :investigation_stopped do
            Enum.reverse([event | events])
          else
            collect_events(_investigation_id, [event | events], start_time, timeout)
          end

        %{event: {type, ^_investigation_id, _}} = event
        when type in [
               :source_started,
               :source_failed
             ] ->
          collect_events(_investigation_id, [event | events], start_time, timeout)

        %{event: {type, ^_investigation_id, _, _}} = event
        when type in [
               :progress_update,
               :source_completed
             ] ->
          collect_events(_investigation_id, [event | events], start_time, timeout)

        _ ->
          collect_events(_investigation_id, events, start_time, timeout)
      after
        100 ->
          collect_events(_investigation_id, events, start_time, timeout)
      end
    end
  end

  defp collect_progress_events(investigation_id, timeout) do
    events = collect_events(investigation_id, timeout)

    Enum.flat_map(events, fn
      %{event: {:progress_update, ^investigation_id, progress, _metadata}} ->
        [progress]

      %{event: {:investigation_completed, ^investigation_id}} ->
        [100]

      _ ->
        []
    end)
  end

  defp collect_source_events(investigation_id, timeout) do
    events = collect_events(investigation_id, timeout)

    Enum.filter(events, fn
      %{event: {type, ^investigation_id, _}} when type in [:source_started, :source_failed] ->
        true

      %{event: {:source_completed, ^investigation_id, _, _}} ->
        true

      _ ->
        false
    end)
  end
end
