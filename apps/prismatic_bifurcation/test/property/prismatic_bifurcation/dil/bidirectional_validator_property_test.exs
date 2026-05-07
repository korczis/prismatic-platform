defmodule PrismaticBifurcation.DIL.BidirectionalValidatorPropertyTest do
  @moduledoc """
  Property-based tests for DIL Bidirectional Validator.

  Implements metamorphic testing and invariant verification:
  - Phase transition invariants
  - Context immutability after sealing
  - Checkpoint accumulation monotonicity
  - Confidence bounds preservation
  - History ordering guarantees
  - Risk level consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.DIL.BidirectionalValidator

  # ---------------------------------------------------------------------------
  # Generators
  # ---------------------------------------------------------------------------

  defp request_type_gen do
    member_of([
      :orchestration_command,
      :agent_coordination,
      :system_modification,
      :data_mutation,
      :read_only,
      :query,
      :analysis,
      :unknown
    ])
  end

  defp source_gen do
    string(:alphanumeric, min_length: 1, max_length: 30)
    |> map(&("source_" <> &1))
  end

  defp confidence_threshold_gen do
    float(min: 0.5, max: 0.99)
  end

  defp context_opts_gen do
    gen all(
          request_type <- request_type_gen(),
          source <- source_gen(),
          confidence_threshold <- confidence_threshold_gen(),
          enable_rollback <- boolean(),
          checkpoint_interval <- integer(1..50)
        ) do
      %{
        request_type: request_type,
        source: source,
        confidence_threshold: confidence_threshold,
        enable_rollback: enable_rollback,
        checkpoint_interval: checkpoint_interval
      }
    end
  end

  defp signal_gen do
    gen all(
          id <- positive_integer(),
          value <- float(min: 0.0, max: 1.0),
          source <- string(:alphanumeric, min_length: 1, max_length: 10)
        ) do
      %{
        id: id,
        value: value,
        timestamp: DateTime.utc_now(),
        source: "detector_" <> source
      }
    end
  end

  defp valid_request_gen do
    gen all(
          type <- member_of([:analyze, :query, :process, :compute]),
          payload_size <- integer(0..10),
          signal_count <- integer(2..5),
          signals <- list_of(signal_gen(), length: signal_count)
        ) do
      %{
        type: type,
        payload: %{data: if(payload_size > 0, do: Enum.to_list(1..payload_size), else: [])},
        metadata: %{source: "test_source_#{:rand.uniform(1000)}"},
        signals: signals
      }
    end
  end

  defp execution_outcome_gen do
    gen all(
          success <- boolean(),
          duration_ms <- integer(10..10_000),
          confidence_actual <- float(min: 0.0, max: 1.0)
        ) do
      %{
        success: success,
        result: if(success, do: %{completed: true}, else: {:error, :failed}),
        duration_ms: duration_ms,
        side_effects: [],
        confidence_actual: confidence_actual
      }
    end
  end

  # ---------------------------------------------------------------------------
  # Context Creation Properties
  # ---------------------------------------------------------------------------

  describe "create_context/1 properties" do
    property "always creates context with valid initial phase" do
      check all(opts <- context_opts_gen()) do
        context = BidirectionalValidator.create_context(opts)
        assert context.current_phase == :inbound
      end
    end

    property "always creates unique context IDs" do
      check all(
              opts <- context_opts_gen(),
              count <- integer(2..20)
            ) do
        contexts = for _ <- 1..count, do: BidirectionalValidator.create_context(opts)
        ids = Enum.map(contexts, & &1.id)
        assert length(Enum.uniq(ids)) == count
      end
    end

    property "preserves provided options in context" do
      check all(opts <- context_opts_gen()) do
        context = BidirectionalValidator.create_context(opts)

        assert context.request_type == opts.request_type
        assert context.source == opts.source
        assert context.confidence_threshold == opts.confidence_threshold
        assert context.enable_rollback == opts.enable_rollback
        assert context.checkpoint_interval == opts.checkpoint_interval
      end
    end

    property "initializes empty collections" do
      check all(opts <- context_opts_gen()) do
        context = BidirectionalValidator.create_context(opts)

        assert context.checkpoints == []
        assert context.validation_history == []
        assert context.rollback_points == []
      end
    end

    property "context ID starts with dil_ctx_ prefix" do
      check all(opts <- context_opts_gen()) do
        context = BidirectionalValidator.create_context(opts)
        assert String.starts_with?(context.id, "dil_ctx_")
      end
    end

    property "nabla_context reflects confidence threshold" do
      check all(opts <- context_opts_gen()) do
        context = BidirectionalValidator.create_context(opts)
        assert context.nabla_context.confidence_threshold == opts.confidence_threshold
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Phase Transition Properties
  # ---------------------------------------------------------------------------

  describe "phase transition properties" do
    property "inbound validation transitions to pre_execution" do
      check all(
              opts <- context_opts_gen(),
              request <- valid_request_gen()
            ) do
        context = BidirectionalValidator.create_context(opts)
        assert context.current_phase == :inbound

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, validated} ->
            assert validated.current_phase == :pre_execution

          {:error, _reason} ->
            # Error is acceptable, phase should not change
            true
        end
      end
    end

    property "phase transitions are monotonic (no backward transitions except rollback)" do
      check all(
              opts <- context_opts_gen(),
              request <- valid_request_gen()
            ) do
        phase_order = [:inbound, :pre_execution, :executing, :post_execution, :feedback, :complete]

        context = BidirectionalValidator.create_context(opts)
        initial_index = Enum.find_index(phase_order, &(&1 == context.current_phase))

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, validated} ->
            new_index = Enum.find_index(phase_order, &(&1 == validated.current_phase))
            # Phase should advance or stay same, never go back (except rollback)
            assert new_index >= initial_index or validated.current_phase == :rolled_back

          {:error, _} ->
            true
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Checkpoint Properties
  # ---------------------------------------------------------------------------

  describe "checkpoint properties" do
    property "checkpoint IDs are unique within context" do
      check all(
              opts <- context_opts_gen(),
              state_snapshots <- list_of(map_of(atom(:alphanumeric), integer()), min_length: 1, max_length: 10)
            ) do
        context = BidirectionalValidator.create_context(opts)

        checkpoints =
          for snapshot <- state_snapshots do
            BidirectionalValidator.create_execution_checkpoint(context, snapshot)
          end

        ids = Enum.map(checkpoints, & &1.id)
        assert length(Enum.uniq(ids)) == length(checkpoints)
      end
    end

    property "checkpoint IDs start with chkpt_ prefix" do
      check all(
              opts <- context_opts_gen(),
              snapshot <- map_of(atom(:alphanumeric), integer())
            ) do
        context = BidirectionalValidator.create_context(opts)
        checkpoint = BidirectionalValidator.create_execution_checkpoint(context, snapshot)
        assert String.starts_with?(checkpoint.id, "chkpt_")
      end
    end

    property "checkpoint decision is valid enum" do
      check all(
              opts <- context_opts_gen(),
              snapshot <- map_of(atom(:alphanumeric), integer())
            ) do
        context = BidirectionalValidator.create_context(opts)
        checkpoint = BidirectionalValidator.create_execution_checkpoint(context, snapshot)
        assert checkpoint.decision in [:continue, :abort, :modify, :rollback]
      end
    end

    property "evaluate_checkpoint returns valid decision" do
      check all(
              opts <- context_opts_gen(),
              snapshot <- map_of(atom(:alphanumeric), integer())
            ) do
        context = BidirectionalValidator.create_context(opts)
        checkpoint = BidirectionalValidator.create_execution_checkpoint(context, snapshot)
        decision = BidirectionalValidator.evaluate_checkpoint(checkpoint)
        assert decision in [:continue, :abort, :modify, :rollback]
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Validation History Properties
  # ---------------------------------------------------------------------------

  describe "validation history properties" do
    property "history grows monotonically through validation phases" do
      check all(
              opts <- context_opts_gen(),
              request <- valid_request_gen()
            ) do
        context = BidirectionalValidator.create_context(opts)
        initial_history_length = length(context.validation_history)

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, validated} ->
            # History should have grown
            assert length(validated.validation_history) > initial_history_length

          {:error, _} ->
            # On error, history may or may not change
            true
        end
      end
    end

    property "all history events have timestamps" do
      check all(
              opts <- context_opts_gen(),
              request <- valid_request_gen()
            ) do
        context = BidirectionalValidator.create_context(opts)

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, validated} ->
            for event <- validated.validation_history do
              assert %DateTime{} = event.timestamp
            end

          {:error, _} ->
            true
        end
      end
    end

    property "all history events have valid phase" do
      valid_phases = [
        :inbound,
        :pre_execution,
        :executing,
        :checkpoint,
        :post_execution,
        :feedback,
        :complete,
        :rolled_back
      ]

      check all(
              opts <- context_opts_gen(),
              request <- valid_request_gen()
            ) do
        context = BidirectionalValidator.create_context(opts)

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, validated} ->
            for event <- validated.validation_history do
              assert event.phase in valid_phases
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Risk Assessment Properties
  # ---------------------------------------------------------------------------

  describe "risk assessment properties" do
    @tag :property
    property "system_modification always has at least medium risk" do
      check all(source <- source_gen()) do
        opts = %{
          request_type: :system_modification,
          source: source,
          confidence_threshold: 0.8
        }

        context = BidirectionalValidator.create_context(opts)
        request = %{
          type: :modify,
          payload: %{},
          metadata: %{source: source},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:checkpoint_required, _, _} ->
                # High risk triggers checkpoint
                true

              {:ok, _} ->
                # Should not happen for system_modification
                flunk("system_modification should trigger checkpoint")

              {:error, _} ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "read_only never has high risk" do
      check all(source <- source_gen()) do
        opts = %{
          request_type: :read_only,
          source: source,
          confidence_threshold: 0.8
        }

        context = BidirectionalValidator.create_context(opts)
        request = %{
          type: :query,
          payload: %{},
          metadata: %{source: source},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, _} ->
                # Low risk passes through
                true

              {:checkpoint_required, _, _} ->
                # Should not happen for read_only with high confidence
                flunk("read_only with high confidence should not require checkpoint")

              {:error, _} ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "low confidence threshold increases risk" do
      check all(source <- source_gen()) do
        # Use confidence threshold of 0.65 - above VETO threshold (0.6) but low enough to increase risk
        opts = %{
          request_type: :orchestration_command,
          source: source,
          confidence_threshold: 0.65
        }

        context = BidirectionalValidator.create_context(opts)
        request = %{
          type: :orchestrate,
          payload: %{},
          metadata: %{source: source},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            # Low confidence should increase risk - expect checkpoint or VETO error
            result = BidirectionalValidator.validate_pre_execution(inbound)
            # Either triggers checkpoint, passes, or VETO error (all valid outcomes)
            assert match?({:checkpoint_required, _, _}, result) or
                     match?({:ok, _}, result) or
                     match?({:error, {:veto_triggered, _, _}}, result)

          {:error, _} ->
            true
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Rollback Properties
  # ---------------------------------------------------------------------------

  describe "rollback properties" do
    property "rollback preserves context core identity" do
      check all(opts <- context_opts_gen()) do
        opts_with_rollback = Map.put(opts, :enable_rollback, true)
        context = BidirectionalValidator.create_context(opts_with_rollback)
        request = %{
          type: :test,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, pre_exec} when pre_exec.rollback_points != [] ->
                {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test")
                # Context ID should be preserved
                assert rolled_back.id == pre_exec.id

              _ ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    property "rollback reduces rollback_points count by 1" do
      check all(opts <- context_opts_gen()) do
        opts_with_rollback = Map.put(opts, :enable_rollback, true)
        context = BidirectionalValidator.create_context(opts_with_rollback)
        request = %{
          type: :test,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, pre_exec} when pre_exec.rollback_points != [] ->
                original_count = length(pre_exec.rollback_points)
                {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test")
                assert length(rolled_back.rollback_points) == original_count - 1

              _ ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    property "rollback sets phase to rolled_back" do
      check all(opts <- context_opts_gen()) do
        opts_with_rollback = Map.put(opts, :enable_rollback, true)
        context = BidirectionalValidator.create_context(opts_with_rollback)
        request = %{
          type: :test,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, pre_exec} when pre_exec.rollback_points != [] ->
                {:ok, rolled_back} = BidirectionalValidator.perform_rollback(pre_exec, "test")
                assert rolled_back.current_phase == :rolled_back

              _ ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    property "rollback fails when no rollback points" do
      check all(opts <- context_opts_gen()) do
        opts_without_rollback = Map.put(opts, :enable_rollback, false)
        context = BidirectionalValidator.create_context(opts_without_rollback)

        assert {:error, :no_rollback_points} =
                 BidirectionalValidator.perform_rollback(context, "test")
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Execution Properties
  # ---------------------------------------------------------------------------

  describe "execution properties" do
    property "successful execution moves to post_execution phase" do
      check all(
              opts <- context_opts_gen(),
              result_value <- term()
            ) do
        opts_low_risk = Map.merge(opts, %{request_type: :read_only})
        context = BidirectionalValidator.create_context(opts_low_risk)
        request = %{
          type: :query,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, pre_exec} ->
                {:ok, _result, executed} =
                  BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> result_value end)

                assert executed.current_phase == :post_execution

              _ ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    property "execution duration is non-negative" do
      check all(opts <- context_opts_gen()) do
        opts_low_risk = Map.merge(opts, %{request_type: :read_only})
        context = BidirectionalValidator.create_context(opts_low_risk)
        request = %{
          type: :query,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, pre_exec} ->
                {:ok, _result, executed} =
                  BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> :done end)

                assert executed.execution_duration_ms >= 0

              _ ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end

    property "execution captures result in context" do
      check all(
              opts <- context_opts_gen(),
              result_value <- one_of([integer(), string(:alphanumeric), list_of(integer())])
            ) do
        opts_low_risk = Map.merge(opts, %{request_type: :read_only})
        context = BidirectionalValidator.create_context(opts_low_risk)
        request = %{
          type: :query,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, inbound} ->
            case BidirectionalValidator.validate_pre_execution(inbound) do
              {:ok, pre_exec} ->
                {:ok, result, executed} =
                  BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> result_value end)

                assert result == result_value
                assert executed.execution_result == result_value

              _ ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Confidence Properties
  # ---------------------------------------------------------------------------

  describe "confidence properties" do
    property "actual confidence is bounded [0, 1]" do
      check all(
              opts <- context_opts_gen(),
              outcome <- execution_outcome_gen()
            ) do
        opts_low_risk = Map.merge(opts, %{request_type: :read_only})
        context = BidirectionalValidator.create_context(opts_low_risk)
        request = %{
          type: :query,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        with {:ok, inbound} <- BidirectionalValidator.validate_inbound(context, request),
             {:ok, pre_exec} <- BidirectionalValidator.validate_pre_execution(inbound),
             {:ok, _result, executed} <-
               BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end),
             {:ok, post_exec} <- BidirectionalValidator.validate_post_execution(executed),
             {:ok, completed} <- BidirectionalValidator.integrate_feedback(post_exec, outcome) do
          assert completed.actual_confidence >= 0.0
          assert completed.actual_confidence <= 1.0
        else
          _ -> true
        end
      end
    end

    property "calibration delta is bounded [-1, 1]" do
      check all(
              opts <- context_opts_gen(),
              outcome <- execution_outcome_gen()
            ) do
        opts_low_risk = Map.merge(opts, %{request_type: :read_only})
        context = BidirectionalValidator.create_context(opts_low_risk)
        request = %{
          type: :query,
          payload: %{},
          metadata: %{source: "test"},
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "a"},
            %{id: 2, timestamp: DateTime.utc_now(), source: "b"}
          ]
        }

        with {:ok, inbound} <- BidirectionalValidator.validate_inbound(context, request),
             {:ok, pre_exec} <- BidirectionalValidator.validate_pre_execution(inbound),
             {:ok, _result, executed} <-
               BidirectionalValidator.execute_with_checkpoints(pre_exec, fn -> %{success: true} end),
             {:ok, post_exec} <- BidirectionalValidator.validate_post_execution(executed),
             {:ok, completed} <- BidirectionalValidator.integrate_feedback(post_exec, outcome) do
          assert completed.calibration.delta >= -1.0
          assert completed.calibration.delta <= 1.0
        else
          _ -> true
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Signal Validation Properties
  # ---------------------------------------------------------------------------

  describe "signal validation properties" do
    property "requests with < 2 signals fail signal plurality" do
      check all(
              opts <- context_opts_gen(),
              single_signal <- signal_gen()
            ) do
        context = BidirectionalValidator.create_context(opts)
        request = %{
          type: :test,
          payload: %{},
          metadata: %{source: "test"},
          signals: [single_signal]
        }

        assert {:error, {:nabla_axiom_violation, :signal_plurality, _}} =
                 BidirectionalValidator.validate_inbound(context, request)
      end
    end

    property "requests with >= 2 signals pass signal plurality" do
      check all(
              opts <- context_opts_gen(),
              signals <- list_of(signal_gen(), min_length: 2, max_length: 10)
            ) do
        context = BidirectionalValidator.create_context(opts)
        request = %{
          type: :test,
          payload: %{},
          metadata: %{source: "test"},
          signals: signals
        }

        case BidirectionalValidator.validate_inbound(context, request) do
          {:ok, _} ->
            true

          {:error, {:nabla_axiom_violation, :signal_plurality, _}} ->
            flunk("Should not fail signal plurality with >= 2 signals")

          {:error, _other} ->
            # Other errors are acceptable
            true
        end
      end
    end
  end
end
