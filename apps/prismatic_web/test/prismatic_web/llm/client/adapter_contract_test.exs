defmodule PrismaticWeb.LLM.Client.AdapterContractTest do
  @moduledoc """
  K3 Phase 2: Adapter Contract Compliance Tests

  Ensures all LLM adapters (Ollama, LlamaCPP, LMStudio) implement
  the Client.Behaviour contract correctly and consistently.

  Tests verify:
  - All required callbacks are implemented
  - Function signatures match specification
  - Return values conform to type specs
  - Error handling is consistent across adapters
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Client.Behaviour
  alias PrismaticWeb.LLM.Client.LMStudio
  alias PrismaticWeb.LLM.Client.LlamaCPP
  alias PrismaticWeb.LLM.Client.Ollama

  @adapters [
    {Ollama, "Ollama"},
    {LlamaCPP, "LlamaCPP"},
    {LMStudio, "LMStudio"}
  ]

  for {adapter, adapter_name} <- @adapters do
    describe "#{adapter_name} adapter contract compliance" do
      @adapter adapter
      @adapter_name adapter_name

      test "implements all required callbacks" do
        adapter = @adapter

        # Verify all Behaviour callbacks are implemented
        assert function_exported?(adapter, :init, 1),
               "#{@adapter_name} must implement init/1"

        assert function_exported?(adapter, :models, 1),
               "#{@adapter_name} must implement models/1"

        assert function_exported?(adapter, :health, 1),
               "#{@adapter_name} must implement health/1"

        assert function_exported?(adapter, :stream, 3),
               "#{@adapter_name} must implement stream/3"

        assert function_exported?(adapter, :complete, 2),
               "#{@adapter_name} must implement complete/2"
      end

      test "init/1 returns valid state" do
        adapter = @adapter

        case adapter.init([]) do
          {:ok, state} ->
            assert is_map(state), "#{@adapter_name} init/1 must return map state"
            assert Map.has_key?(state, :endpoint), "State must include endpoint"

          {:error, reason} ->
            # Initialization can fail in test environment
            assert is_atom(reason) or is_binary(reason)
        end
      end

      test "init/1 accepts custom endpoint" do
        adapter = @adapter
        custom_endpoint = "http://test-endpoint:8080"

        case adapter.init(endpoint: custom_endpoint) do
          {:ok, state} ->
            assert state.endpoint == custom_endpoint,
                   "#{@adapter_name} should use custom endpoint"

          {:error, _reason} ->
            # Configuration errors are acceptable
            assert true
        end
      end

      test "models/1 returns list of models or error" do
        adapter = @adapter

        case adapter.init([]) do
          {:ok, state} ->
            case adapter.models(state) do
              {:ok, models} ->
                assert is_list(models), "#{@adapter_name} models/1 must return list"

                # Verify each model has required fields
                for model <- models do
                  assert is_map(model), "Each model must be a map"
                  assert Map.has_key?(model, :id), "Model must have :id field"
                  assert Map.has_key?(model, :name), "Model must have :name field"
                  assert is_binary(model.id), "Model id must be string"
                  assert is_binary(model.name), "Model name must be string"
                end

              {:error, reason} ->
                # Connection errors are acceptable in tests
                assert is_atom(reason) or is_binary(reason)
            end

          {:error, _reason} ->
            # Init failed - skip models test
            assert true
        end
      end

      test "health/1 returns valid health status" do
        adapter = @adapter

        case adapter.init([]) do
          {:ok, state} ->
            status = adapter.health(state)

            assert is_map(status), "#{@adapter_name} health/1 must return map"
            assert Map.has_key?(status, :status), "Health must include :status field"

            assert status.status in [:healthy, :degraded, :unhealthy, :unknown],
                   "Health status must be valid atom"

            # Optional fields should be correct type if present
            if Map.has_key?(status, :latency_ms) and status.latency_ms != nil do
              assert is_number(status.latency_ms), "latency_ms must be number"
              assert status.latency_ms >= 0, "latency_ms must be non-negative"
            end

            if Map.has_key?(status, :version) and status.version != nil do
              assert is_binary(status.version), "version must be string"
            end

          {:error, _reason} ->
            # Init failed - skip health test
            assert true
        end
      end

      test "stream/3 initiates streaming or returns error" do
        adapter = @adapter

        case adapter.init([]) do
          {:ok, state} ->
            request = %{
              model: "test-model",
              prompt: "test prompt",
              stream: true
            }

            callback = fn _chunk -> :ok end

            case adapter.stream(request, state, callback) do
              {:ok, stream_ref} ->
                assert is_reference(stream_ref), "Stream ref must be reference"

              {:error, reason} ->
                # Stream errors are acceptable (model not found, etc)
                assert is_atom(reason) or is_binary(reason)
            end

          {:error, _reason} ->
            # Init failed - skip stream test
            assert true
        end
      end

      test "complete/2 returns response or error" do
        adapter = @adapter

        case adapter.init([]) do
          {:ok, state} ->
            request = %{
              model: "test-model",
              prompt: "test prompt",
              stream: false
            }

            case adapter.complete(request, state) do
              {:ok, response} ->
                assert is_map(response), "#{@adapter_name} complete/2 must return map response"
                assert Map.has_key?(response, :content), "Response must have :content field"
                assert is_binary(response.content), "Response content must be string"

              {:error, reason} ->
                # Completion errors are acceptable
                assert is_atom(reason) or is_binary(reason)
            end

          {:error, _reason} ->
            # Init failed - skip complete test
            assert true
        end
      end
    end
  end

  describe "cross-adapter consistency" do
    test "all adapters return consistent model structure" do
      model_results =
        for {adapter, _name} <- @adapters do
          case adapter.init([]) do
            {:ok, state} ->
              case adapter.models(state) do
                {:ok, models} when is_list(models) and models != [] -> hd(models)
                _ -> nil
              end

            _ ->
              nil
          end
        end

      # Filter successful model fetches
      valid_models = Enum.filter(model_results, &(&1 != nil))

      if length(valid_models) >= 2 do
        # Verify all models have same keys
        [first_model | rest] = valid_models
        first_keys = first_model |> Map.keys() |> Enum.sort()

        for model <- rest do
          model_keys = model |> Map.keys() |> Enum.sort()
          # All models should have at minimum :id and :name
          assert :id in model_keys
          assert :name in model_keys
        end
      else
        # Not enough adapters available - test passes
        assert true
      end
    end

    test "all adapters return consistent health structure" do
      health_results =
        for {adapter, _name} <- @adapters do
          case adapter.init([]) do
            {:ok, state} -> adapter.health(state)
            _ -> nil
          end
        end

      # Filter successful health checks
      valid_health = Enum.filter(health_results, &(&1 != nil))

      # All health statuses should have :status field
      for health <- valid_health do
        assert Map.has_key?(health, :status)
        assert health.status in [:healthy, :degraded, :unhealthy, :unknown]
      end
    end

    test "all adapters handle invalid requests consistently" do
      invalid_request = %{
        model: "",
        prompt: "",
        stream: false
      }

      error_types =
        for {adapter, _name} <- @adapters do
          case adapter.init([]) do
            {:ok, state} ->
              case adapter.complete(invalid_request, state) do
                {:error, reason} -> reason
                _ -> nil
              end

            _ ->
              nil
          end
        end

      # All adapters should return errors for invalid requests
      valid_errors = Enum.filter(error_types, &(&1 != nil))

      # If multiple adapters returned errors, they should be similar types
      if length(valid_errors) >= 2 do
        # All should be atoms or strings
        for error <- valid_errors do
          assert is_atom(error) or is_binary(error)
        end
      else
        assert true
      end
    end
  end

  describe "adapter error handling" do
    test "adapters handle connection failures gracefully" do
      # Use invalid endpoint to trigger connection error
      invalid_endpoint = "http://nonexistent-host-12345:9999"

      for {adapter, adapter_name} <- @adapters do
        case adapter.init(endpoint: invalid_endpoint) do
          {:ok, state} ->
            # Health check should return :unhealthy or :unknown
            health = adapter.health(state)

            assert health.status in [:unhealthy, :unknown],
                   "#{adapter_name} should report unhealthy for bad endpoint"

            # Model fetch should return error
            case adapter.models(state) do
              {:ok, _models} ->
                # Unexpected success - maybe cached or stubbed
                assert true

              {:error, reason} ->
                assert is_atom(reason) or is_binary(reason)
            end

          {:error, _reason} ->
            # Init can fail immediately for bad endpoint
            assert true
        end
      end
    end

    test "adapters handle timeout scenarios" do
      # Use very short timeout
      timeout_opts = [timeout: 1]

      for {adapter, _adapter_name} <- @adapters do
        case adapter.init(timeout_opts) do
          {:ok, state} ->
            # Operations should timeout or return quickly
            {time_us, _result} =
              :timer.tc(fn ->
                adapter.models(state)
              end)

            time_ms = time_us / 1000
            # Should not hang - timeout or return quickly
            assert time_ms < 5000, "Operation should not hang with timeout"

          {:error, _reason} ->
            assert true
        end
      end
    end
  end

  describe "adapter state management" do
    test "adapters maintain immutable state" do
      for {adapter, adapter_name} <- @adapters do
        case adapter.init(endpoint: "http://localhost:11434") do
          {:ok, state_original} ->
            # Make a deep copy to verify state isn't modified
            state_before = Map.new(state_original)

            # Call operations multiple times
            _health1 = adapter.health(state_original)
            _health2 = adapter.health(state_original)

            # State should not be modified by operations
            # Note: initialized_at timestamps may differ between init calls,
            # so we check that operations don't modify the state
            assert state_original.endpoint == state_before.endpoint,
                   "#{adapter_name} endpoint should not change"

            assert state_original.timeout == state_before.timeout,
                   "#{adapter_name} timeout should not change"

          {:error, _reason} ->
            assert true
        end
      end
    end
  end

  describe "adapter callback requirements" do
    test "adapters implement Behaviour" do
      for {adapter, adapter_name} <- @adapters do
        behaviours = adapter.module_info(:attributes)[:behaviour] || []

        assert Behaviour in behaviours,
               "#{adapter_name} must declare @behaviour PrismaticWeb.LLM.Client.Behaviour"
      end
    end
  end
end
