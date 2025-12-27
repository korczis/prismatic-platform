defmodule Prismatic.AIAD.Quality.ContractLoader do
  @moduledoc """
  Contract loader and validator for the Mycelial Quality Organism.

  Loads YAML contracts from file, parses them into structured data,
  and validates their schema and content integrity.

  ## Usage

      {:ok, contract} = ContractLoader.load_contract(".aiad/quality/contract.yml")
      :ok = ContractLoader.validate_contract(contract)
  """

  alias Prismatic.AIAD.Quality.DigestCalculator

  @required_fields [:version, :contract_type, :authority, :doctrine, :gates, :modes]
  @required_gate_layers [:l1_logic, :l2_neural, :l3_linguistic]
  @required_modes [:precommit, :prepush, :ci, :release]

  def load_contract(contract_path) when is_binary(contract_path) do
    if File.exists?(contract_path) do
      try do
        content = File.read!(contract_path)
        {:ok, contract_data} = YamlElixir.read_from_string(content)

        # Convert string keys to atoms for easier access
        contract = atomize_keys(contract_data)

        {:ok, contract}
      rescue
        error ->
          {:error, "Failed to load contract: #{inspect(error)}"}
      end
    else
      {:error, "Contract file not found: #{contract_path}"}
    end
  end

  def validate_contract(contract) when is_map(contract) do
    with :ok <- validate_required_fields(contract),
         :ok <- validate_contract_version(contract),
         :ok <- validate_gates_structure(contract),
         :ok <- validate_modes_structure(contract),
         :ok <- validate_evolution_config(contract),
         :ok <- validate_debt_config(contract) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def get_contract_digest(contract_path) do
    DigestCalculator.calculate_file_digest(contract_path, :sha256)
  end

  def verify_contract_integrity(contract_path, expected_digest) do
    DigestCalculator.verify_file_digest(contract_path, expected_digest, :sha256)
  end

  # ============================================================================
  # VALIDATION FUNCTIONS
  # ============================================================================

  defp validate_required_fields(contract) do
    missing_fields = Enum.filter(@required_fields, fn field ->
      not Map.has_key?(contract, field)
    end)

    if Enum.empty?(missing_fields) do
      :ok
    else
      {:error, "Missing required fields: #{Enum.join(missing_fields, ", ")}"}
    end
  end

  defp validate_contract_version(contract) do
    version = contract[:version]

    if is_binary(version) and String.match?(version, ~r/^\d+\.\d+\.\d+$/) do
      :ok
    else
      {:error, "Invalid contract version format: #{inspect(version)}"}
    end
  end

  defp validate_gates_structure(contract) do
    gates = contract[:gates]

    if is_map(gates) do
      missing_layers = Enum.filter(@required_gate_layers, fn layer ->
        not Map.has_key?(gates, layer)
      end)

      if Enum.empty?(missing_layers) do
        validate_gate_definitions(gates)
      else
        {:error, "Missing gate layers: #{Enum.join(missing_layers, ", ")}"}
      end
    else
      {:error, "Gates must be a map structure"}
    end
  end

  defp validate_gate_definitions(gates) do
    # Validate each gate has required fields
    validation_results =
      Enum.map(gates, fn {layer, layer_gates} ->
        if is_map(layer_gates) do
          Enum.all?(layer_gates, fn {_gate_name, gate_config} ->
            is_map(gate_config) and
              Map.has_key?(gate_config, :description) and
              Map.has_key?(gate_config, :thresholds)
          end)
        else
          false
        end
      end)

    if Enum.all?(validation_results) do
      :ok
    else
      {:error, "Invalid gate definitions - gates must have description and thresholds"}
    end
  end

  defp validate_modes_structure(contract) do
    modes = contract[:modes]

    if is_map(modes) do
      missing_modes = Enum.filter(@required_modes, fn mode ->
        not Map.has_key?(modes, mode)
      end)

      if Enum.empty?(missing_modes) do
        validate_mode_definitions(modes)
      else
        {:error, "Missing execution modes: #{Enum.join(missing_modes, ", ")}"}
      end
    else
      {:error, "Modes must be a map structure"}
    end
  end

  defp validate_mode_definitions(modes) do
    # Validate each mode has required fields
    validation_results =
      Enum.map(modes, fn {_mode_name, mode_config} ->
        is_map(mode_config) and
          Map.has_key?(mode_config, :description) and
          Map.has_key?(mode_config, :gates_enabled) and
          Map.has_key?(mode_config, :time_budget_ms)
      end)

    if Enum.all?(validation_results) do
      :ok
    else
      {:error, "Invalid mode definitions - modes must have description, gates_enabled, and time_budget_ms"}
    end
  end

  defp validate_evolution_config(contract) do
    if Map.has_key?(contract, :evolution) do
      evolution = contract[:evolution]

      if is_map(evolution) and
           Map.has_key?(evolution, :gate_stress_model) and
           Map.has_key?(evolution, :strictness_escalation) do
        :ok
      else
        {:error, "Evolution config must include gate_stress_model and strictness_escalation"}
      end
    else
      :ok  # Evolution config is optional
    end
  end

  defp validate_debt_config(contract) do
    if Map.has_key?(contract, :debt) do
      debt = contract[:debt]

      if is_map(debt) and
           Map.has_key?(debt, :types) and
           Map.has_key?(debt, :limits) do
        :ok
      else
        {:error, "Debt config must include types and limits"}
      end
    else
      :ok  # Debt config is optional
    end
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp atomize_keys(map) when is_map(map) do
    map
    |> Enum.map(fn {key, value} ->
      atom_key = if is_binary(key), do: String.to_atom(key), else: key
      atom_value = atomize_keys(value)
      {atom_key, atom_value}
    end)
    |> Enum.into(%{})
  end

  defp atomize_keys(list) when is_list(list) do
    Enum.map(list, &atomize_keys/1)
  end

  defp atomize_keys(value), do: value

  def get_enabled_gates_for_mode(contract, mode) when is_atom(mode) do
    mode_config = contract.modes[mode]

    case mode_config[:gates_enabled] do
      "all" ->
        extract_all_gate_names(contract.gates)

      gate_list when is_list(gate_list) ->
        Enum.map(gate_list, fn gate_str ->
          if String.contains?(gate_str, ".") do
            [layer, gate] = String.split(gate_str, ".", parts: 2)
            {String.to_atom(layer), String.to_atom(gate)}
          else
            String.to_atom(gate_str)
          end
        end)

      _ ->
        []
    end
  end

  defp extract_all_gate_names(gates) do
    Enum.flat_map(gates, fn {layer, layer_gates} ->
      Enum.map(layer_gates, fn {gate_name, _config} ->
        {layer, gate_name}
      end)
    end)
  end

  def get_gate_config(contract, gate_identifier) do
    case gate_identifier do
      {layer, gate_name} ->
        contract.gates[layer][gate_name]

      gate_name when is_atom(gate_name) ->
        # Search across all layers
        Enum.find_value(contract.gates, fn {_layer, layer_gates} ->
          layer_gates[gate_name]
        end)

      _ ->
        nil
    end
  end

  def get_mode_config(contract, mode) when is_atom(mode) do
    contract.modes[mode]
  end
end