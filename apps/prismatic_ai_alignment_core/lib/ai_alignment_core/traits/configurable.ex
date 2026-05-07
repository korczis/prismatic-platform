defmodule PrismaticAiAlignmentCore.Traits.Configurable do
  @moduledoc """
  Runtime configuration management trait for alignment adapters.

  This trait provides dynamic configuration capabilities for alignment
  adapters, enabling runtime parameter adjustment, configuration validation,
  and adaptive behavior tuning without recompilation.

  ## Configuration Operations

  - `:configure` - Apply new configuration to adapter
  - `:get_config` - Retrieve current adapter configuration
  - `:validate_config` - Validate configuration before application

  ## Examples

      defmodule MyAlignmentAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Configurable

        def configure(adapter, config, opts) do
          # Apply new configuration
          validated_config = validate_and_normalize(config)
          updated_adapter = %{adapter | config: validated_config}
          {:ok, updated_adapter}
        end

        def get_config(adapter) do
          {:ok, adapter.config}
        end

        def validate_config(adapter, config) do
          # Validate all config parameters
          errors = []
          errors = if Map.get(config, :confidence_threshold) < 0 or Map.get(config, :confidence_threshold) > 1 do
            [{:confidence_threshold, "must be between 0 and 1"} | errors]
          else
            errors
          end
          if errors == [], do: :ok, else: {:error, errors}
        end
      end

  ## Doctests

      defmodule TestConfigurableAdapter do
        @behaviour PrismaticAiAlignmentCore.Traits.Configurable
        defstruct [:config]
      ...>
        def new, do: %__MODULE__{config: %{confidence_threshold: 0.8, max_iterations: 100}}
      ...>
        def configure(%__MODULE__{} = adapter, config, _opts) do
          merged_config = Map.merge(adapter.config, config)
          updated_adapter = %{adapter | config: merged_config}
          {:ok, updated_adapter}
        end
      ...>
        def get_config(%__MODULE__{config: config}) do
          {:ok, config}
        end
      ...>
        def validate_config(%__MODULE__{}, config) do
          errors = []
          errors = if threshold = Map.get(config, :confidence_threshold) do
            if threshold < 0 or threshold > 1 do
              [{:confidence_threshold, "must be between 0 and 1"} | errors]
            else
              errors
            end
          else
            errors
          end
          if errors == [], do: :ok, else: {:error, errors}
        end
      end
      adapter = TestConfigurableAdapter.new()
      {:ok, config} = TestConfigurableAdapter.get_config(adapter)
      config.confidence_threshold
      0.8
      {:ok, updated} = TestConfigurableAdapter.configure(adapter, %{confidence_threshold: 0.95}, %{})
      {:ok, new_config} = TestConfigurableAdapter.get_config(updated)
      new_config.confidence_threshold
      0.95
      TestConfigurableAdapter.validate_config(adapter, %{confidence_threshold: 1.5})
      {:error, [{:confidence_threshold, "must be between 0 and 1"}]}

  """

  @type adapter :: term()
  @type config :: map()
  @type validation_error :: {atom(), String.t()}
  @type error :: term()
  @type opts :: keyword() | map()

  @doc """
  Applies new configuration to the adapter.

  Returns `{:ok, updated_adapter}` with the new configuration applied,
  or `{:error, reason}` on configuration failure.

  ## Configuration Parameters

  ### Epistemic Parameters
  - `:confidence_threshold` - Minimum confidence for decisions (0.0 to 1.0)
  - `:decay_rate` - Temporal confidence decay rate (0.0 to 1.0)
  - `:min_signals` - Minimum signals for belief formation (integer ≥ 2)
  - `:trinity_gate_threshold` - Trinity Gate pass threshold (0.0 to 1.0)

  ### Mycelial Parameters
  - `:max_propagation_depth` - Maximum knowledge propagation depth
  - `:sync_interval_ms` - Knowledge synchronization interval
  - `:merge_strategy` - CRDT merge strategy (:lww | :mvr | :crdt)

  ### Performance Parameters
  - `:max_iterations` - Maximum reasoning iterations
  - `:timeout_ms` - Operation timeout in milliseconds
  - `:batch_size` - Batch size for bulk operations

  ### Safety Parameters
  - `:enable_safety_checks` - Enable safety validation (boolean)
  - `:halt_on_violation` - Halt on axiom violation (boolean)
  - `:emergency_threshold` - Emergency halt confidence threshold

  ## Configuration Merging

  New configuration is merged with existing configuration:
  - Provided values override existing values
  - Unprovided values remain unchanged
  - Invalid values trigger validation errors

  ## Examples

      adapter = %MyAdapter{config: %{confidence_threshold: 0.8}}
      MyAdapter.configure(adapter, %{
        confidence_threshold: 0.95,
        max_iterations: 1000,
        enable_safety_checks: true
      }, %{})
      {:ok, %MyAdapter{config: %{confidence_threshold: 0.95, max_iterations: 1000, enable_safety_checks: true}}}

      MyAdapter.configure(adapter, %{confidence_threshold: 1.5}, %{})
      {:error, {:invalid_config, {:confidence_threshold, "must be between 0 and 1"}}}

      # Partial configuration update
      MyAdapter.configure(adapter, %{max_iterations: 500}, %{})
      {:ok, %MyAdapter{config: %{confidence_threshold: 0.8, max_iterations: 500}}}

  """
  @callback configure(adapter(), config(), opts()) :: {:ok, adapter()} | {:error, error()}

  @doc """
  Retrieves the current adapter configuration.

  Returns `{:ok, config}` with the current configuration map,
  or `{:error, reason}` on retrieval failure.

  ## Configuration Structure

  The returned configuration includes all active parameters:

  - Epistemic configuration
  - Mycelial network configuration
  - Performance tuning parameters
  - Safety and validation settings
  - Adapter-specific extensions

  ## Examples

      adapter = %MyAdapter{config: %{
        confidence_threshold: 0.95,
        max_iterations: 1000,
        enable_safety_checks: true
      }}
      MyAdapter.get_config(adapter)
      {:ok, %{
        confidence_threshold: 0.95,
        max_iterations: 1000,
        enable_safety_checks: true
      }}

      uninitialized_adapter = %MyAdapter{config: nil}
      MyAdapter.get_config(uninitialized_adapter)
      {:error, :no_config}

  """
  @callback get_config(adapter()) :: {:ok, config()} | {:error, error()}

  @doc """
  Validates configuration before application.

  Returns `:ok` if configuration is valid,
  or `{:error, [validation_error]}` with list of validation errors.

  This callback is optional - adapters can skip explicit validation
  and rely on runtime errors during configuration application.

  ## Validation Rules

  ### Type Validation
  - Numeric parameters must be numbers
  - Boolean parameters must be boolean
  - Enum parameters must be in allowed set

  ### Range Validation
  - `confidence_threshold` must be 0.0 to 1.0
  - `decay_rate` must be 0.0 to 1.0
  - `min_signals` must be ≥ 2
  - `max_iterations` must be > 0

  ### Logical Validation
  - `emergency_threshold` < `confidence_threshold`
  - `sync_interval_ms` > 0
  - `timeout_ms` > 0

  ## Examples

      adapter = %MyAdapter{}
      valid_config = %{
        confidence_threshold: 0.95,
        max_iterations: 1000,
        enable_safety_checks: true
      }
      MyAdapter.validate_config(adapter, valid_config)
      :ok

      invalid_config = %{
        confidence_threshold: 1.5,  # Out of range
        max_iterations: -100,        # Negative value
        min_signals: 1               # Below minimum
      }
      MyAdapter.validate_config(adapter, invalid_config)
      {:error, [
        {:confidence_threshold, "must be between 0 and 1"},
        {:max_iterations, "must be positive"},
        {:min_signals, "must be at least 2"}
      ]}

      type_mismatch_config = %{
        confidence_threshold: "high",  # Wrong type
        enable_safety_checks: "yes"    # Wrong type
      }
      MyAdapter.validate_config(adapter, type_mismatch_config)
      {:error, [
        {:confidence_threshold, "must be a float between 0 and 1"},
        {:enable_safety_checks, "must be boolean"}
      ]}

  """
  @callback validate_config(adapter(), config()) :: :ok | {:error, [validation_error()]}

  @optional_callbacks validate_config: 2

  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      config: :map,
      validation_error: {:tuple, [:atom, :string]}
    }
  end

  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      max_config_size: 65_536,
      config_format: :map,
      default_config: %{
        confidence_threshold: 0.8,
        decay_rate: 0.95,
        min_signals: 2,
        trinity_gate_threshold: 0.8,
        max_propagation_depth: 10,
        sync_interval_ms: 5000,
        merge_strategy: :lww,
        max_iterations: 100,
        timeout_ms: 30_000,
        batch_size: 100,
        enable_safety_checks: true,
        halt_on_violation: false,
        emergency_threshold: 0.5
      },
      required_params: [:confidence_threshold, :min_signals],
      numeric_params: [
        :confidence_threshold,
        :decay_rate,
        :trinity_gate_threshold,
        :emergency_threshold
      ],
      integer_params: [
        :min_signals,
        :max_propagation_depth,
        :sync_interval_ms,
        :max_iterations,
        :timeout_ms,
        :batch_size
      ],
      boolean_params: [
        :enable_safety_checks,
        :halt_on_violation
      ],
      enum_params: %{
        merge_strategy: [:lww, :mvr, :crdt, :consensus]
      }
    }
  end
end
