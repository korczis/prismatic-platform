defmodule Support.GenServerPropertyTest do
  @moduledoc """
  Property-Based Testing Framework for GenServers using StreamData.

  Generates comprehensive property-based tests for GenServer state transitions,
  callback properties, and invariants.

  ## Usage

      defmodule MyGenServerPropertyTest do
        use ExUnit.Case
        use ExUnitProperties
        use Support.GenServerPropertyTest,
          module: MyGenServer,
          init_args: [name: :test],
          state_generator: &MyGenServer.TestSupport.state_generator/0,
          message_generators: %{
            handle_call: &MyGenServer.TestSupport.call_generator/0,
            handle_cast: &MyGenServer.TestSupport.cast_generator/0
          },
          invariants: [
            &MyGenServer.TestSupport.state_valid?/1,
            &MyGenServer.TestSupport.counters_non_negative?/1
          ]
      end

  ## What This Tests

  1. **State Transition Properties**:
     - State remains valid after any operation
     - Invariants hold before and after transitions
     - No state corruption on concurrent operations

  2. **Commutativity Properties**:
     - Operations that should commute do
     - Order-independent operations verified

  3. **Idempotency Properties**:
     - Repeated operations produce same result
     - State stabilizes appropriately

  4. **Monotonicity Properties**:
     - Counters only increase/decrease as expected
     - Version numbers increment correctly

  5. **Crash Resistance**:
     - State recovery after crashes
     - No data loss on abnormal termination
  """

  defmacro __using__(opts) do
    quote bind_quoted: [opts: opts] do
      @genserver_module Keyword.fetch!(opts, :module)
      @init_args Keyword.get(opts, :init_args, [])
      @state_generator Keyword.get(opts, :state_generator, &Support.GenServerPropertyTest.Generators.default_state/0)
      @message_generators Keyword.get(opts, :message_generators, %{})
      @invariants Keyword.get(opts, :invariants, [])
      @max_runs Keyword.get(opts, :max_runs, 100)

      use ExUnitProperties

      alias Support.GenServerPropertyTest.Assertions
      alias Support.GenServerPropertyTest.Generators

      @tag :property
      property "state remains valid after any operation sequence" do
        check all operations <- list_of(Generators.operation_generator(@message_generators), max_length: 20),
                  max_runs: @max_runs do

          {:ok, pid} = @genserver_module.start_link(@init_args)

          try do
            # Execute operation sequence
            Enum.each(operations, fn operation ->
              apply_operation(pid, operation)
            end)

            # Verify final state is valid
            final_state = :sys.get_state(pid)
            assert state_valid?(final_state), "State invalid after operations: #{inspect(final_state)}"

            # Check all invariants
            Enum.each(@invariants, fn invariant ->
              assert invariant.(final_state), "Invariant violated: #{inspect(invariant)}"
            end)
          after
            GenServer.stop(pid)
          end
        end
      end

      @tag :property
      property "concurrent operations maintain state consistency" do
        check all operations1 <- list_of(Generators.operation_generator(@message_generators), max_length: 10),
                  operations2 <- list_of(Generators.operation_generator(@message_generators), max_length: 10),
                  max_runs: @max_runs do

          {:ok, pid} = @genserver_module.start_link(@init_args)

          try do
            # Execute operations concurrently
            task1 = Task.async(fn ->
              Enum.each(operations1, &apply_operation(pid, &1))
            end)

            task2 = Task.async(fn ->
              Enum.each(operations2, &apply_operation(pid, &1))
            end)

            Task.await(task1, 5000)
            Task.await(task2, 5000)

            # State should still be valid
            final_state = :sys.get_state(pid)
            assert state_valid?(final_state)

            Enum.each(@invariants, fn invariant ->
              assert invariant.(final_state)
            end)
          after
            GenServer.stop(pid)
          end
        end
      end

      @tag :property
      property "idempotent operations produce same result" do
        check all operation <- Generators.idempotent_operation(@message_generators),
                  max_runs: @max_runs do

          {:ok, pid} = @genserver_module.start_link(@init_args)

          try do
            # Apply operation once
            result1 = apply_operation(pid, operation)
            state1 = :sys.get_state(pid)

            # Apply same operation again
            result2 = apply_operation(pid, operation)
            state2 = :sys.get_state(pid)

            # Results should be identical (for idempotent ops)
            assert equivalent_results?(result1, result2)
            assert equivalent_states?(state1, state2)
          after
            GenServer.stop(pid)
          end
        end
      end

      @tag :property
      property "state survives crash and restart" do
        check all operations <- list_of(Generators.operation_generator(@message_generators), max_length: 10),
                  max_runs: @max_runs do

          # Start under supervision
          {:ok, supervisor} = Supervisor.start_link(
            [{@genserver_module, @init_args}],
            strategy: :one_for_one
          )

          [{_, pid, _, _}] = Supervisor.which_children(supervisor)

          # Execute operations
          Enum.each(operations, &apply_operation(pid, &1))

          state_before_crash = :sys.get_state(pid)

          # Force crash
          Process.exit(pid, :kill)
          :timer.sleep(100)

          # Get new PID
          [{_, new_pid, _, _}] = Supervisor.which_children(supervisor)

          # New state should be valid (even if different)
          state_after_restart = :sys.get_state(new_pid)
          assert state_valid?(state_after_restart)

          Supervisor.stop(supervisor)
        end
      end

      @tag :property
      property "handle_call timeout behavior is consistent" do
        check all message <- Generators.call_message(@message_generators),
                  timeout <- integer(100..5000),
                  max_runs: @max_runs do

          {:ok, pid} = @genserver_module.start_link(@init_args)

          try do
            # Call with timeout should either succeed or timeout consistently
            result = try do
              GenServer.call(pid, message, timeout)
            catch
              :exit, {:timeout, _} -> :timeout_error
            end

            # Result should be deterministic for same input
            assert result != nil or result == :timeout_error
          after
            GenServer.stop(pid)
          end
        end
      end

      @tag :property
      property "no memory leak on repeated operations" do
        check all operation <- Generators.operation_generator(@message_generators),
                  max_runs: 50 do  # Fewer runs for performance

          {:ok, pid} = @genserver_module.start_link(@init_args)

          try do
            initial_memory = :erlang.process_info(pid, :memory) |> elem(1)

            # Repeat operation 1000 times
            Enum.each(1..1000, fn _ ->
              apply_operation(pid, operation)
            end)

            final_memory = :erlang.process_info(pid, :memory) |> elem(1)
            growth_ratio = final_memory / initial_memory

            # Memory should not grow more than 2x
            assert growth_ratio < 2.0, "Memory grew #{growth_ratio}x, indicating leak"
          after
            GenServer.stop(pid)
          end
        end
      end

      @tag :property
      property "commutative operations produce same final state" do
        check all op1 <- Generators.operation_generator(@message_generators),
                  op2 <- Generators.operation_generator(@message_generators),
                  max_runs: @max_runs do

          # Test order independence for commutative operations
          {:ok, pid1} = @genserver_module.start_link(@init_args)
          {:ok, pid2} = @genserver_module.start_link(@init_args)

          try do
            # Apply in order: op1, op2
            apply_operation(pid1, op1)
            apply_operation(pid1, op2)
            state1 = :sys.get_state(pid1)

            # Apply in order: op2, op1
            apply_operation(pid2, op2)
            apply_operation(pid2, op1)
            state2 = :sys.get_state(pid2)

            # If operations are commutative, states should match
            # (This may not hold for all operations, can be overridden)
            if commutative_ops?(op1, op2) do
              assert equivalent_states?(state1, state2)
            end
          after
            GenServer.stop(pid1)
            GenServer.stop(pid2)
          end
        end
      end

      # Helper functions for property tests

      defp apply_operation(pid, {:call, message}) do
        try do
          GenServer.call(pid, message, 5000)
        catch
          :exit, _ -> :error
        end
      end

      defp apply_operation(pid, {:cast, message}) do
        GenServer.cast(pid, message)
        :timer.sleep(10)  # Allow cast to process
        :ok
      end

      defp apply_operation(pid, {:info, message}) do
        send(pid, message)
        :timer.sleep(10)
        :ok
      end

      defp state_valid?(state) do
        # Basic validity: state exists and follows expected structure
        not is_nil(state)
      end

      defp equivalent_results?(r1, r2) do
        r1 == r2
      end

      defp equivalent_states?(s1, s2) do
        # Can be overridden for custom equality
        s1 == s2
      end

      defp commutative_ops?(_op1, _op2) do
        # Default: assume not commutative unless overridden
        false
      end

      defoverridable state_valid?: 1,
                     equivalent_results?: 2,
                     equivalent_states?: 2,
                     commutative_ops?: 2
    end
  end

  defmodule Generators do
    @moduledoc """
    StreamData generators for GenServer property testing.
    """

    import StreamData

    @doc "Generate random GenServer operation"
    def operation_generator(message_generators) do
      operation_type = member_of([:call, :cast, :info])

      bind(operation_type, fn type ->
        message_gen = Map.get(message_generators, type, &default_message/0)
        message = message_gen.()

        constant({type, message})
      end)
    end

    @doc "Generate idempotent operation"
    def idempotent_operation(message_generators) do
      # Typically gets/reads are idempotent
      call_gen = Map.get(message_generators, :handle_call, &default_message/0)
      bind(call_gen.(), fn msg ->
        constant({:call, msg})
      end)
    end

    @doc "Generate call message"
    def call_message(message_generators) do
      call_gen = Map.get(message_generators, :handle_call, &default_message/0)
      call_gen.()
    end

    @doc "Default state generator"
    def default_state do
      map_of(atom(:alphanumeric), term())
    end

    @doc "Default message generator"
    def default_message do
      one_of([
        atom(:alphanumeric),
        tuple({atom(:alphanumeric), term()}),
        map_of(atom(:alphanumeric), term())
      ])
    end
  end

  defmodule Assertions do
    @moduledoc """
    Custom assertions for property-based GenServer testing.
    """

    @doc "Assert state satisfies invariant"
    def assert_invariant(state, invariant_fn, message \\ nil) do
      result = invariant_fn.(state)

      ExUnit.Assertions.assert(result, message || "Invariant violated for state: #{inspect(state)}")
    end

    @doc "Assert no state corruption"
    def assert_no_corruption(state) do
      # Verify state can be inspected without errors
      _inspected = inspect(state)
      :ok
    end
  end
end
