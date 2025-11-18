defmodule PrismaticWeb.Ops.CognitiveOps.ParameterValidation do
  @moduledoc """
  Comprehensive parameter validation for Cognitive AI/ML Operations.

  Validates all operation parameters with AI/ML-specific checks:
  - Model architecture specifications
  - Hyperparameter ranges and constraints
  - Dataset specifications and validation
  - Compute resource requirements
  - Training configuration validation
  - Inference configuration validation
  """

  @doc """
  Validate all parameters for a cognitive operation.

  Returns `{:ok, validated_params}` or `{:error, validation_errors}`.
  """
  @spec validate_parameters(term(), term()) :: :ok | {:error, term()}
  def validate_parameters(parameter_schema, provided_params) do
    errors =
      parameter_schema
      |> Enum.map(fn {param_name, schema} ->
        validate_single_parameter(param_name, schema, provided_params)
      end)
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(errors) do
      {:ok, apply_defaults(parameter_schema, provided_params)}
    else
      {:error, errors}
    end
  end

  @doc """
  Validate model architecture specification.
  """
  @spec validate_model_architecture(term()) :: :ok | {:error, term()}
  def validate_model_architecture(architecture_spec) do
    required_fields = [:model_type, :layers, :parameters]

    missing_fields = Enum.reject(required_fields, &Map.has_key?(architecture_spec, &1))

    if Enum.empty?(missing_fields) do
      case validate_architecture_type(architecture_spec.model_type) do
        :ok -> {:ok, architecture_spec}
        error -> error
      end
    else
      {:error, {:missing_architecture_fields, missing_fields}}
    end
  end

  @doc """
  Validate hyperparameter configuration.
  """
  @spec validate_hyperparameters(term(), term()) :: :ok | {:error, term()}
  def validate_hyperparameters(hyperparams, allowed_ranges) do
    errors =
      hyperparams
      |> Enum.map(fn {param, value} ->
        case Map.get(allowed_ranges, param) do
          nil -> {:error, {:unknown_hyperparameter, param}}
          range -> validate_hyperparameter_range(param, value, range)
        end
      end)
      |> Enum.filter(&match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, hyperparams}
    else
      {:error, errors}
    end
  end

  @doc """
  Validate dataset specification.
  """
  @spec validate_dataset_spec(term()) :: :ok | {:error, term()}
  def validate_dataset_spec(dataset_spec) do
    with :ok <- validate_dataset_source(dataset_spec),
         :ok <- validate_dataset_format(dataset_spec),
         :ok <- validate_dataset_size(dataset_spec),
         :ok <- validate_data_splits(dataset_spec) do
      {:ok, dataset_spec}
    end
  end

  @doc """
  Validate compute resource requirements.
  """
  @spec validate_compute_resources(term()) :: :ok | {:error, term()}
  def validate_compute_resources(resource_spec) do
    validations = [
      validate_gpu_requirements(resource_spec),
      validate_cpu_requirements(resource_spec),
      validate_memory_requirements(resource_spec),
      validate_storage_requirements(resource_spec)
    ]

    errors = Enum.filter(validations, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, resource_spec}
    else
      {:error, errors}
    end
  end

  # Private validation functions

  defp validate_single_parameter(param_name, schema, provided_params) do
    value = Map.get(provided_params, param_name) || Map.get(provided_params, to_string(param_name))

    cond do
      # Required parameter missing
      schema.required && is_nil(value) ->
        {:error, {:required_parameter_missing, param_name}}

      # Parameter provided, validate it
      not is_nil(value) ->
        validate_parameter_value(param_name, value, schema)

      # Optional parameter not provided
      true ->
        nil
    end
  end

  defp validate_parameter_value(param_name, value, schema) do
    with :ok <- validate_type(param_name, value, schema.type),
         :ok <- validate_constraints(param_name, value, schema) do
      nil
    else
      {:error, reason} -> {:error, {param_name, reason}}
    end
  end

  defp validate_type(_param_name, value, :string) when is_binary(value), do: :ok
  defp validate_type(_param_name, value, :integer) when is_integer(value), do: :ok
  defp validate_type(_param_name, value, :float) when is_float(value) or is_integer(value), do: :ok
  defp validate_type(_param_name, value, :boolean) when is_boolean(value), do: :ok
  defp validate_type(_param_name, value, :list) when is_list(value), do: :ok
  defp validate_type(_param_name, value, :map) when is_map(value), do: :ok

  defp validate_type(_param_name, value, expected_type) do
    {:error, {:invalid_type, "Expected #{expected_type}, got #{inspect(value)}"}}
  end

  defp validate_constraints(param_name, value, schema) do
    validations = [
      validate_min_max(value, schema),
      validate_length(value, schema),
      validate_in_list(value, schema),
      validate_pattern(value, schema),
      validate_custom(param_name, value, schema)
    ]

    case Enum.find(validations, &match?({:error, _}, &1)) do
      nil -> :ok
      error -> error
    end
  end

  defp validate_min_max(value, schema) when is_number(value) do
    cond do
      Map.has_key?(schema, :min) && value < schema.min ->
        {:error, {:value_too_small, "Minimum: #{schema.min}"}}

      Map.has_key?(schema, :max) && value > schema.max ->
        {:error, {:value_too_large, "Maximum: #{schema.max}"}}

      true ->
        :ok
    end
  end

  defp validate_min_max(_value, _schema), do: :ok

  defp validate_length(value, schema) when is_list(value) do
    length = length(value)

    cond do
      Map.has_key?(schema, :min_length) && length < schema.min_length ->
        {:error, {:list_too_short, "Minimum length: #{schema.min_length}"}}

      Map.has_key?(schema, :max_length) && length > schema.max_length ->
        {:error, {:list_too_long, "Maximum length: #{schema.max_length}"}}

      true ->
        :ok
    end
  end

  defp validate_length(_value, _schema), do: :ok

  defp validate_in_list(value, schema) do
    if Map.has_key?(schema, :in) && value not in schema.in do
      {:error, {:invalid_value, "Must be one of: #{inspect(schema.in)}"}}
    else
      :ok
    end
  end

  defp validate_pattern(value, schema) when is_binary(value) do
    if Map.has_key?(schema, :pattern) do
      if Regex.match?(schema.pattern, value) do
        :ok
      else
        {:error, {:pattern_mismatch, "Must match pattern: #{inspect(schema.pattern)}"}}
      end
    else
      :ok
    end
  end

  defp validate_pattern(_value, _schema), do: :ok

  defp validate_custom(param_name, value, schema) do
    if Map.has_key?(schema, :validator) do
      schema.validator.(param_name, value)
    else
      :ok
    end
  end

  defp validate_architecture_type(model_type) do
    valid_types = [
      :transformer,
      :cnn,
      :rnn,
      :lstm,
      :gru,
      :gan,
      :vae,
      :autoencoder,
      :resnet,
      :bert,
      :gpt,
      :diffusion,
      :ensemble,
      :custom
    ]

    if model_type in valid_types do
      :ok
    else
      {:error, {:invalid_model_type, "Must be one of: #{inspect(valid_types)}"}}
    end
  end

  defp validate_hyperparameter_range(param, value, range) do
    case range do
      %{min: min, max: max} ->
        if value >= min && value <= max do
          :ok
        else
          {:error, {:hyperparameter_out_of_range, "#{param} must be between #{min} and #{max}"}}
        end

      %{values: allowed_values} ->
        if value in allowed_values do
          :ok
        else
          {:error, {:invalid_hyperparameter_value, "#{param} must be one of: #{inspect(allowed_values)}"}}
        end

      _ ->
        :ok
    end
  end

  defp validate_dataset_source(dataset_spec) do
    if Map.has_key?(dataset_spec, :source) && is_binary(dataset_spec.source) do
      :ok
    else
      {:error, :missing_dataset_source}
    end
  end

  defp validate_dataset_format(dataset_spec) do
    valid_formats = [:csv, :json, :parquet, :tfrecord, :pytorch, :hdf5, :custom]

    if Map.get(dataset_spec, :format) in valid_formats do
      :ok
    else
      {:error, {:invalid_dataset_format, "Must be one of: #{inspect(valid_formats)}"}}
    end
  end

  defp validate_dataset_size(dataset_spec) do
    if Map.has_key?(dataset_spec, :size) && is_integer(dataset_spec.size) && dataset_spec.size > 0 do
      :ok
    else
      {:error, :invalid_dataset_size}
    end
  end

  defp validate_data_splits(dataset_spec) do
    if Map.has_key?(dataset_spec, :splits) do
      splits = dataset_spec.splits
      total = Map.get(splits, :train, 0) + Map.get(splits, :validation, 0) + Map.get(splits, :test, 0)

      if abs(total - 1.0) < 0.01 do
        :ok
      else
        {:error, {:invalid_data_splits, "Train/validation/test splits must sum to 1.0"}}
      end
    else
      :ok
    end
  end

  defp validate_gpu_requirements(resource_spec) do
    if Map.has_key?(resource_spec, :gpu_count) do
      gpu_count = resource_spec.gpu_count

      if is_integer(gpu_count) && gpu_count >= 0 && gpu_count <= 16 do
        :ok
      else
        {:error, {:invalid_gpu_count, "Must be between 0 and 16"}}
      end
    else
      :ok
    end
  end

  defp validate_cpu_requirements(resource_spec) do
    if Map.has_key?(resource_spec, :cpu_cores) do
      cpu_cores = resource_spec.cpu_cores

      if is_integer(cpu_cores) && cpu_cores > 0 && cpu_cores <= 128 do
        :ok
      else
        {:error, {:invalid_cpu_cores, "Must be between 1 and 128"}}
      end
    else
      :ok
    end
  end

  defp validate_memory_requirements(resource_spec) do
    if Map.has_key?(resource_spec, :memory_gb) do
      memory_gb = resource_spec.memory_gb

      if is_number(memory_gb) && memory_gb > 0 && memory_gb <= 1024 do
        :ok
      else
        {:error, {:invalid_memory, "Must be between 1 and 1024 GB"}}
      end
    else
      :ok
    end
  end

  defp validate_storage_requirements(resource_spec) do
    if Map.has_key?(resource_spec, :storage_gb) do
      storage_gb = resource_spec.storage_gb

      if is_number(storage_gb) && storage_gb > 0 && storage_gb <= 10_240 do
        :ok
      else
        {:error, {:invalid_storage, "Must be between 1 and 10240 GB"}}
      end
    else
      :ok
    end
  end

  defp apply_defaults(parameter_schema, provided_params) do
    Enum.reduce(parameter_schema, provided_params, fn {param_name, schema}, acc ->
      if Map.has_key?(schema, :default) && !Map.has_key?(acc, param_name) do
        Map.put(acc, param_name, schema.default)
      else
        acc
      end
    end)
  end
end
