defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapter.MyceliumIntegration do
  @moduledoc """
  Mycelium Network Integration for Lean4 Formal Proof Validation.

  This module provides coordination-ready integration with the Prismatic Mycelium
  network, enabling distributed formal proof verification and cross-adapter validation
  coordination through the Blackboard pattern.

  ## Features

  - **Service Registration**: Register Lean4 validator in Mycelium network
  - **Proof Result Sharing**: Publish validation results to Blackboard
  - **Cross-Adapter Coordination**: Coordinate with Prolog and Nabla adapters
  - **Evidence Correlation**: Enable multi-modal proof verification
  - **Health Status Reporting**: Report adapter health to network
  - **Distributed Caching**: Share proof results across instances

  ## Architecture

  ```
  Lean4 Adapter → MyceliumIntegration → Blackboard → Mycelium Network
                                        ↓
                                   Other Validators (Prolog, Nabla)
  ```

  ## Usage

  ### Service Registration

      # Register Lean4 validator on startup
      {:ok, service_info} = MyceliumIntegration.register_service(%{
        enabled: true,
        share_results: true,
        cache_ttl: :timer.minutes(30)
      })

  ### Publish Validation Results

      # After validation completes
      :ok = MyceliumIntegration.publish_proof_result(
        theorem: "theorem add_comm (a b : Nat) : a + b = b + a",
        proof: "by simp [Nat.add_comm]",
        result: %{status: :validated, confidence: 1.0}
      )

  ### Query Cached Results

      # Check if proof already validated
      case MyceliumIntegration.get_cached_result(theorem_hash) do
        {:ok, cached_result} -> cached_result
        {:error, :not_found} -> perform_validation()
      end

  ### Subscribe to Validation Events

      # Subscribe to related validation events
      {:ok, ref} = MyceliumIntegration.subscribe_validation_events()

  ## Configuration

      config :prismatic, Prismatic.Validation.Adapters.ReferenceLeanAdapter,
        mycelium: %{
          enabled: true,
          service_name: :lean4_validator,
          share_results: true,
          cache_ttl: :timer.minutes(30),
          blackboard_frame: "validation_lean4"
        }

  ## Implementation Notes

  This integration is **coordination-ready** - it provides full Blackboard integration
  while being lightweight and non-intrusive. The Lean4 adapter works standalone, and
  Mycelium coordination is an optional enhancement activated via configuration.

  ## Distributed Validation

  When multiple Lean4 adapter instances are running:

  1. **Result Sharing**: Validation results shared via Blackboard
  2. **Deduplication**: Identical proofs validated only once
  3. **Load Distribution**: Heavy proofs distributed across instances
  4. **Collective Intelligence**: Multi-instance theorem caching

  ## Cross-Adapter Coordination

  Coordination with other validation adapters:

  - **Prolog**: Share logical consistency results
  - **Nabla**: Share epistemic validation results
  - **Multi-Modal**: Enable tri-modal validation workflows
  """

  require Logger

  alias Prismatic.Kernel.Blackboard
  alias Prismatic.Mycelium.Coordinator
  alias Prismatic.Runtime.Adapter, as: RuntimeAdapter

  @service_name :lean4_validator
  @blackboard_frame "validation_lean4"
  @default_cache_ttl :timer.minutes(30)

  @type config :: %{
          enabled: boolean(),
          service_name: atom(),
          share_results: boolean(),
          cache_ttl: non_neg_integer(),
          blackboard_frame: String.t()
        }

  @type service_info :: %{
          service_name: atom(),
          registered_at: DateTime.t(),
          capabilities: [atom()],
          status: :active | :inactive
        }

  @type validation_result :: %{
          theorem: String.t(),
          proof: String.t(),
          result: map(),
          validated_at: DateTime.t(),
          confidence: float(),
          adapter_version: String.t()
        }

  ## Public API

  @doc """
  Registers the Lean4 validator as a service in the Mycelium network.

  ## Parameters

  - `config` - Configuration map with:
    - `:enabled` - Whether to enable Mycelium integration (default: false)
    - `:share_results` - Whether to publish results to Blackboard (default: true)
    - `:cache_ttl` - Time-to-live for cached results (default: 30 minutes)

  ## Returns

  - `{:ok, service_info}` - Service registration successful
  - `{:error, reason}` - Registration failed

  ## Examples

      {:ok, service} = MyceliumIntegration.register_service(%{enabled: true})
      # => {:ok, %{service_name: :lean4_validator, status: :active, ...}}
  """
  @spec register_service(map()) :: {:ok, service_info()} | {:error, term()}
  def register_service(config \\ %{}) do
    config = normalize_config(config)

    if config.enabled do
      service_metadata = %{
        type: :validation_adapter,
        capabilities: [:formal_proof, :type_checking, :proof_validation, :theorem_verification],
        adapter: :lean4,
        version: "1.0.0",
        blackboard_frame: config.blackboard_frame,
        cache_ttl: config.cache_ttl
      }

      # Try to register with Mycelium Coordinator
      case register_with_coordinator(config.service_name, service_metadata) do
        :ok ->
          service_info = %{
            service_name: config.service_name,
            registered_at: DateTime.utc_now(),
            capabilities: service_metadata.capabilities,
            status: :active,
            config: config
          }

          # Store service info in Blackboard
          store_service_info(service_info)

          Logger.info("Lean4 validator registered with Mycelium network: #{config.service_name}")
          {:ok, service_info}

        {:error, reason} ->
          Logger.warning("Failed to register Lean4 validator with Mycelium: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.debug("Mycelium integration disabled for Lean4 validator")
      {:ok, %{service_name: config.service_name, status: :inactive}}
    end
  end

  @doc """
  Publishes a formal proof validation result to the Blackboard.

  Results are stored in the validation frame and made available to other
  validators and coordination processes.

  ## Parameters

  - `theorem` - Theorem statement (string)
  - `proof` - Proof term or tactic (string)
  - `result` - Validation result map with status, confidence, details

  ## Returns

  - `:ok` - Result published successfully
  - `{:error, reason}` - Publication failed

  ## Examples

      :ok = MyceliumIntegration.publish_proof_result(
        "theorem test (x : Nat) : x = x",
        "by refl",
        %{status: :validated, confidence: 1.0, execution_time_ms: 5}
      )
  """
  @spec publish_proof_result(String.t(), String.t(), map()) :: :ok | {:error, term()}
  def publish_proof_result(theorem, proof, result) do
    validation_result = %{
      theorem: theorem,
      proof: proof,
      result: result,
      validated_at: DateTime.utc_now(),
      confidence: Map.get(result, :confidence, 0.0),
      adapter_version: "1.0.0",
      theorem_hash: hash_theorem(theorem, proof)
    }

    key = "lean4_result_#{validation_result.theorem_hash}"

    case Blackboard.put(@blackboard_frame, key, validation_result) do
      :ok ->
        Logger.debug(
          "Published Lean4 validation result to Blackboard: #{String.slice(theorem, 0..50)}..."
        )

        # Emit mycelial signal for successful validation
        emit_validation_signal(validation_result)
        :ok

      {:error, reason} ->
        Logger.warning("Failed to publish Lean4 result to Blackboard: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Retrieves a cached validation result from the Blackboard.

  ## Parameters

  - `theorem` - Theorem statement
  - `proof` - Proof term

  ## Returns

  - `{:ok, cached_result}` - Cached result found
  - `{:error, :not_found}` - No cached result available

  ## Examples

      case MyceliumIntegration.get_cached_result("theorem test...", "by refl") do
        {:ok, result} -> IO.puts("Using cached result")
        {:error, :not_found} -> IO.puts("Must validate")
      end
  """
  @spec get_cached_result(String.t(), String.t()) ::
          {:ok, validation_result()} | {:error, :not_found}
  def get_cached_result(theorem, proof) do
    theorem_hash = hash_theorem(theorem, proof)
    key = "lean4_result_#{theorem_hash}"

    case Blackboard.get(@blackboard_frame, key) do
      nil ->
        {:error, :not_found}

      cached_result ->
        # Check if result is still valid (TTL)
        if result_valid?(cached_result) do
          Logger.debug("Found cached Lean4 validation result: #{theorem_hash}")
          {:ok, cached_result}
        else
          Logger.debug("Cached result expired: #{theorem_hash}")
          {:error, :not_found}
        end
    end
  end

  @doc """
  Reports health status to the Mycelium network.

  ## Parameters

  - `health_status` - Health status map with:
    - `:status` - :healthy | :degraded | :unhealthy
    - `:latency_ms` - Average validation latency
    - `:last_check` - Timestamp of last health check

  ## Returns

  - `:ok` - Health status reported
  - `{:error, reason}` - Report failed

  ## Examples

      :ok = MyceliumIntegration.report_health(%{
        status: :healthy,
        latency_ms: 15,
        last_check: DateTime.utc_now()
      })
  """
  @spec report_health(map()) :: :ok | {:error, term()}
  def report_health(health_status) do
    health_record =
      Map.merge(health_status, %{
        service: @service_name,
        reported_at: DateTime.utc_now(),
        adapter: :lean4
      })

    case Blackboard.put(@blackboard_frame, "health_#{@service_name}", health_record) do
      :ok ->
        Logger.debug("Reported Lean4 validator health: #{health_status.status}")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to report health status: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Coordinates a validation request with other adapters.

  This enables multi-modal validation where Lean4, Prolog, and Nabla
  adapters work together to validate a claim.

  ## Parameters

  - `validation_id` - Unique validation identifier
  - `request_data` - Validation request map

  ## Returns

  - `:ok` - Coordination initiated
  - `{:error, reason}` - Coordination failed

  ## Examples

      :ok = MyceliumIntegration.coordinate_validation("val-123", %{
        theorem: "...",
        proof: "...",
        coordinating_adapters: [:prolog, :nabla]
      })
  """
  @spec coordinate_validation(String.t(), map()) :: :ok | {:error, term()}
  def coordinate_validation(validation_id, request_data) do
    coordination_request = %{
      validation_id: validation_id,
      adapter: :lean4,
      request_data: request_data,
      requested_at: DateTime.utc_now(),
      status: :pending
    }

    # Emit step_enqueued event for Runtime coordination
    RuntimeAdapter.step_enqueued(
      @service_name,
      validation_id,
      coordination_request,
      :lean4_validator,
      "lean4-#{validation_id}"
    )

    case Blackboard.put(@blackboard_frame, "coordination_#{validation_id}", coordination_request) do
      :ok ->
        Logger.info("Initiated validation coordination: #{validation_id}")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to coordinate validation: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Retrieves configuration for Mycelium integration.

  ## Returns

  Current configuration map

  ## Examples

      config = MyceliumIntegration.get_config()
      # => %{enabled: true, service_name: :lean4_validator, ...}
  """
  @spec get_config() :: config()
  def get_config do
    %{
      enabled: get_config_value(:enabled, false),
      service_name: @service_name,
      share_results: get_config_value(:share_results, true),
      cache_ttl: get_config_value(:cache_ttl, @default_cache_ttl),
      blackboard_frame: @blackboard_frame
    }
  end

  ## Private Functions

  @spec normalize_config(map()) :: config()
  defp normalize_config(config) do
    %{
      enabled: Map.get(config, :enabled, false),
      service_name: Map.get(config, :service_name, @service_name),
      share_results: Map.get(config, :share_results, true),
      cache_ttl: Map.get(config, :cache_ttl, @default_cache_ttl),
      blackboard_frame: Map.get(config, :blackboard_frame, @blackboard_frame)
    }
  end

  @spec register_with_coordinator(atom(), map()) :: :ok | {:error, term()}
  defp register_with_coordinator(service_name, metadata) do
    # Check if Mycelium Coordinator is available
    case Process.whereis(Coordinator) do
      nil ->
        Logger.debug("Mycelium Coordinator not available, skipping registration")
        :ok

      _pid ->
        # Coordinator is available, try to emit signal
        try do
          Coordinator.emit_signal(:growth_opportunity, :strong, %{
            service: service_name,
            metadata: metadata,
            registered_at: DateTime.utc_now()
          })

          :ok
        rescue
          error ->
            Logger.warning("Failed to emit Mycelium signal: #{inspect(error)}")
            {:error, error}
        end
    end
  end

  @spec store_service_info(service_info()) :: :ok | {:error, term()}
  defp store_service_info(service_info) do
    Blackboard.put(@blackboard_frame, "service_#{service_info.service_name}", service_info)
  end

  @spec emit_validation_signal(validation_result()) :: :ok
  defp emit_validation_signal(validation_result) do
    # Check if Coordinator is available
    case Process.whereis(Coordinator) do
      nil ->
        :ok

      _pid ->
        try do
          strength =
            if validation_result.confidence >= 0.9 do
              :strong
            else
              :moderate
            end

          Coordinator.emit_signal(:nutrient_abundant, strength, %{
            service: @service_name,
            validation_result: validation_result.theorem_hash,
            confidence: validation_result.confidence
          })

          :ok
        rescue
          _error -> :ok
        end
    end
  end

  @spec hash_theorem(String.t(), String.t()) :: String.t()
  defp hash_theorem(theorem, proof) do
    :crypto.hash(:sha256, "#{theorem}::#{proof}")
    |> Base.encode16(case: :lower)
    |> String.slice(0..15)
  end

  @spec result_valid?(validation_result()) :: boolean()
  defp result_valid?(result) do
    ttl = get_config_value(:cache_ttl, @default_cache_ttl)
    validated_at = Map.get(result, :validated_at, DateTime.utc_now())
    age_ms = DateTime.diff(DateTime.utc_now(), validated_at, :millisecond)

    age_ms < ttl
  end

  @spec get_config_value(atom(), any()) :: any()
  defp get_config_value(key, default) do
    Application.get_env(:prismatic, __MODULE__, %{})
    |> Map.get(key, default)
  end
end
