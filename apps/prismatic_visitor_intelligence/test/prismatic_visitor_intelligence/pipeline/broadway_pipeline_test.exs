defmodule PrismaticVisitorIntelligence.Pipeline.BroadwayPipelineTest do
  @moduledoc """
  Unit test suite for PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline.

  The Broadway topology itself (producer/processors/batchers) is not started
  in this suite -- `handle_message/3`, `handle_batch/4` and `handle_failed/2`
  are plain functions that Broadway invokes as callbacks, so they are called
  directly here without spinning up the full pipeline or a database.

  This suite specifically exercises the rescue clauses that were recently
  typed with concrete exception lists:

  - `check_compliance/1` rescues `ArgumentError` and `FunctionClauseError`
    raised deep inside `DecisionEngine.check_consent/1` for malformed event
    fields (e.g. a non-map `:headers` value hitting `check_dnt/1`'s
    `when is_map(headers)` guard).
  - `check_suppression_list/1` rescues `ArgumentError` raised by
    `:ets.lookup/2` against `:gdpr_suppression_list` -- a table that is
    genuinely absent in this app's supervision tree (see
    `PrismaticVisitorIntelligence.Application`, which only starts `Cache`
    and `TelemetrySupervisor`; `GDPR.SuppressionList` is not wired in) and
    is not created anywhere in this test run either. This is a real,
    currently-reachable gap: it is exercised here as-is rather than papered
    over with a stub.
  - `extract_features/1`'s `IntentExtractor.extract/1` rescue (`rescue _ ->`)
    is provably dead code on any input because `IntentExtractor` has a
    trailing `extract(_session), do: default_features()` clause -- verified
    by reading its source, not assumed.
  - `metrics/0`'s rescue only catches `ArgumentError`, but the real failure
    mode when the pipeline is not running is an uncatchable `:exit` signal
    from `Broadway.Topology.producer_names/1`. This is a documented,
    pre-existing gap (see the comment above the rescue in the lib module)
    and is exercised here to prove the gap is real, not to work around it.
  """

  use ExUnit.Case, async: false

  alias Broadway.Message
  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline

  defp valid_event(overrides \\ %{}) do
    # ip_address/user_agent feed generate_session_id/1's deterministic hash,
    # and :visitor_sessions is a shared ETS table for the whole test run, so
    # each call gets a unique combination by default to avoid unrelated
    # tests accidentally colliding on the same session (and thus being
    # treated as a "returning visitor"). Tests that specifically want a
    # repeat visit pass an explicit ip_address/user_agent override.
    unique = :erlang.unique_integer([:positive])

    Map.merge(
      %{
        ip_address: "203.0.113.#{rem(unique, 250) + 1}",
        user_agent: "regression-test-agent/#{unique}",
        page_url: "/pricing",
        timestamp: DateTime.utc_now()
      },
      overrides
    )
  end

  defp message_for(event) do
    %Message{data: event, acknowledger: {Broadway.NoopAcknowledger, nil, nil}}
  end

  # ==========================================================================
  # handle_message/3 - happy path
  # ==========================================================================

  describe "handle_message/3 - well-formed event" do
    test "processes the event end-to-end and routes a new session to the enrichment batcher" do
      message = message_for(valid_event())

      result = BroadwayPipeline.handle_message(:default, message, %{})

      assert %Message{status: :ok, batcher: :enrichment} = result

      assert %{
               event_id: event_id,
               session_id: session_id,
               visitor_fingerprint: fingerprint,
               behavioral_features: behavioral_features,
               intent_features: intent_features,
               timing_features: timing_features,
               is_returning: false
             } = result.data

      assert is_binary(event_id)
      assert is_binary(session_id)
      assert is_binary(fingerprint)
      assert is_map(behavioral_features)
      assert is_map(intent_features)
      assert is_map(timing_features)
    end

    test "routes a second event for the same visitor to the storage batcher (returning visitor)" do
      # generate_session_id/1 is a deterministic hash of ip_address+user_agent,
      # so replaying the same event twice deterministically produces the
      # same session_id, and Cache.update_session/2 flips is_returning to
      # true on the second call.
      event = valid_event(%{ip_address: "203.0.113.222", user_agent: "returning-agent/1.0"})

      first = BroadwayPipeline.handle_message(:default, message_for(event), %{})
      assert %Message{status: :ok, batcher: :enrichment} = first

      second = BroadwayPipeline.handle_message(:default, message_for(event), %{})
      assert %Message{status: :ok, batcher: :storage} = second
      assert second.data.is_returning == true
    end
  end

  # ==========================================================================
  # handle_message/3 - check_compliance/1 rescue (FunctionClauseError)
  # ==========================================================================

  describe "handle_message/3 - check_compliance/1 malformed input" do
    test "fails the message with :compliance_check_failed when :headers is present but not a map" do
      # check_dnt_internal/1 only defaults :headers to %{} when the key is
      # absent from the event. Setting it explicitly to a non-map value
      # reaches DecisionEngine.check_dnt/1's `when is_map(headers)` guard
      # with a non-map argument, reproducing a genuine FunctionClauseError
      # that check_compliance/1's rescue converts into a failed message.
      message = message_for(valid_event(%{headers: "not-a-map"}))

      result = BroadwayPipeline.handle_message(:default, message, %{})

      assert %Message{status: {:failed, :compliance_check_failed}} = result
    end
  end

  # ==========================================================================
  # handle_message/3 - check_suppression_list/1 missing-table rescue
  # ==========================================================================

  describe "handle_message/3 - check_suppression_list/1 missing ETS table" do
    test "still processes the event (fail-open) when :gdpr_suppression_list does not exist" do
      refute :gdpr_suppression_list in :ets.all()

      message = message_for(valid_event())
      result = BroadwayPipeline.handle_message(:default, message, %{})

      assert %Message{status: :ok} = result
    end
  end

  # ==========================================================================
  # handle_failed/2
  # ==========================================================================

  describe "handle_failed/2" do
    test "returns the same messages unchanged and emits a messages_failed telemetry event" do
      failed_message = Message.failed(message_for(valid_event()), :some_reason)

      handler_id = "broadway-pipeline-test-handle-failed-#{:erlang.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :visitor_intelligence, :broadway, :messages_failed],
        fn _event, measurements, _metadata, _config ->
          send(test_pid, {:telemetry_captured, measurements})
        end,
        nil
      )

      result = BroadwayPipeline.handle_failed([failed_message], %{})

      assert result == [failed_message]
      assert_receive {:telemetry_captured, %{count: 1}}, 1_000

      :telemetry.detach(handler_id)
    end
  end

  # ==========================================================================
  # metrics/0 - documented pre-existing exit gap
  # ==========================================================================

  describe "metrics/0" do
    test "exits with :noproc when the pipeline is not running instead of returning a rescued error" do
      # metrics/0's `rescue _ in ArgumentError` assumes
      # Broadway.ConfigStorage.get_module/0 raises when :config_storage is
      # unset. In this umbrella, deps/broadway/mix.exs declares a default
      # application env of `config_storage: :persistent_term`, so that
      # ArgumentError branch is never actually reached. What really happens
      # is Broadway.Topology.producer_names/1 (called from
      # Broadway.producer_names/1 inside metrics/0) executing
      # `exit({:noproc, ...})` because no pipeline is registered under this
      # module's name -- an :exit signal that `rescue` cannot intercept.
      result =
        try do
          {:returned, BroadwayPipeline.metrics()}
        catch
          :exit, reason -> {:exited, reason}
        end

      assert {:exited, {:noproc, _}} = result
    end
  end

  # ==========================================================================
  # push_event/1 and push_events/1 - pipeline not started
  # ==========================================================================

  describe "push_event/1 and push_events/1 when the pipeline is not started" do
    test "push_event/1 exits instead of returning {:error, reason}" do
      result =
        try do
          {:returned, BroadwayPipeline.push_event(valid_event())}
        catch
          :exit, reason -> {:exited, reason}
        end

      assert {:exited, _reason} = result
    end

    test "push_events/1 exits instead of returning {:error, reason}" do
      result =
        try do
          {:returned, BroadwayPipeline.push_events([valid_event(), valid_event()])}
        catch
          :exit, reason -> {:exited, reason}
        end

      assert {:exited, _reason} = result
    end
  end

  # ==========================================================================
  # handle_batch/4 (:analytics clause - no DB/enrichment dependency)
  # ==========================================================================

  describe "handle_batch/4 with :analytics batcher" do
    test "passes messages through unchanged and emits batch telemetry" do
      messages = [message_for(valid_event()), message_for(valid_event())]

      handler_id = "broadway-pipeline-test-analytics-batch-#{:erlang.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :visitor_intelligence, :broadway, :batch],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:batch_telemetry, measurements, metadata})
        end,
        nil
      )

      result = BroadwayPipeline.handle_batch(:analytics, messages, %{}, %{})

      assert result == messages
      assert_receive {:batch_telemetry, %{count: 2}, %{batcher: :analytics, status: :success}}, 1_000

      :telemetry.detach(handler_id)
    end
  end

  # ==========================================================================
  # broadcast_candidates_enriched/3, broadcast_role_inferred/3,
  # broadcast_inference_completed/3, broadcast_session_updated/3
  # ==========================================================================

  describe "customer PubSub broadcast helpers" do
    setup do
      customer_id = "cust_#{:erlang.unique_integer([:positive])}"
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:customer_#{customer_id}")
      {:ok, customer_id: customer_id}
    end

    test "broadcast_candidates_enriched/3 publishes to the customer topic", %{customer_id: customer_id} do
      BroadwayPipeline.broadcast_candidates_enriched("sess_1", customer_id, [%{name: "Alice"}])

      assert_receive {:candidates_enriched, %{session_id: "sess_1", customer_id: ^customer_id, candidates_count: 1}},
                     1_000
    end

    test "broadcast_role_inferred/3 publishes to the customer topic", %{customer_id: customer_id} do
      BroadwayPipeline.broadcast_role_inferred("sess_1", customer_id, %{
        primary_role: "cto",
        confidence: 0.8
      })

      assert_receive {:role_inferred, %{session_id: "sess_1", customer_id: ^customer_id, role: "cto"}},
                     1_000
    end

    test "broadcast_inference_completed/3 publishes to the customer topic", %{customer_id: customer_id} do
      BroadwayPipeline.broadcast_inference_completed("sess_1", customer_id, %{done: true})

      assert_receive {:inference_completed, %{session_id: "sess_1", customer_id: ^customer_id, data: %{done: true}}},
                     1_000
    end

    test "broadcast_session_updated/3 publishes to the customer topic", %{customer_id: customer_id} do
      BroadwayPipeline.broadcast_session_updated("sess_1", customer_id, %{field: :updated})

      assert_receive {:session_updated, %{session_id: "sess_1", customer_id: ^customer_id, update: %{field: :updated}}},
                     1_000
    end
  end
end
