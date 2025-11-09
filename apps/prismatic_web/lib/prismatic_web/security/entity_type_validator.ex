defmodule PrismaticWeb.Security.EntityTypeValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Entity Type Validation Module

  Provides secure entity type validation to prevent atom table exhaustion attacks.

  ## Security Considerations

  This module implements a critical security pattern to prevent malicious users from
  exhausting the Erlang atom table by sending arbitrary strings that would be
  converted to atoms. The atom table has a finite size (~1M atoms by default) and
  cannot be garbage collected, making it a potential attack vector.

  ## Usage

      iex> alias PrismaticWeb.Security.EntityTypeValidator
      iex> EntityTypeValidator.validate("agent")
      {:ok, :agent}
      iex> EntityTypeValidator.validate("malicious_string")
      {:error, :invalid_entity_type}

  ## Whitelist Management

  The valid entity types are defined in `@valid_entity_types` and should be updated
  when new legitimate entity types are added to the system.

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :entity_type_validation]`
  """

  require Logger

  # Whitelist of legitimate entity types used in the cognition system.
  # This list should be updated when new entity types are added.
  @valid_entity_types [
    "agent",
    "society",
    "user",
    "system",
    "task",
    "workflow",
    "coordination",
    "collaboration",
    "execution",
    "investigation",
    "analysis",
    "report",
    "evidence",
    "modality",
    "trait"
  ]

  @typedoc "Valid entity type atoms"
  @type entity_type ::
          :agent
          | :society
          | :user
          | :system
          | :task
          | :workflow
          | :coordination
          | :collaboration
          | :execution
          | :investigation
          | :analysis
          | :report
          | :evidence
          | :modality
          | :trait

  @doc """
  Validates an entity type string and safely converts to atom.

  Returns `{:ok, atom}` for valid entity types, `{:error, :invalid_entity_type}` otherwise.

  ## Examples

      iex> EntityTypeValidator.validate("agent")
      {:ok, :agent}

      iex> EntityTypeValidator.validate("malicious_input")
      {:error, :invalid_entity_type}
  """
  @spec validate(String.t()) :: {:ok, entity_type()} | {:error, :invalid_entity_type}
  def validate(entity_type) when is_binary(entity_type) do
    if entity_type in @valid_entity_types do
      # Safe to convert - entity type is whitelisted
      # Use String.to_atom/1 for whitelisted values only (bounded atom creation)
      atom = String.to_atom(entity_type)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :entity_type_validation],
        %{count: 1},
        %{entity_type: entity_type, result: :valid}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown entity types
      Logger.warning(
        "SECURITY: Invalid entity type validation attempted",
        entity_type: entity_type,
        valid_types: @valid_entity_types
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :entity_type_validation],
        %{count: 1},
        %{entity_type: entity_type, result: :invalid, severity: :warning}
      )

      {:error, :invalid_entity_type}
    end
  end

  def validate(_), do: {:error, :invalid_entity_type}

  @doc """
  Returns the list of valid entity types.

  ## Examples

      iex> EntityTypeValidator.valid_types()
      ["agent", "society", "user", ...]
  """
  @spec valid_types() :: [String.t()]
  def valid_types, do: @valid_entity_types

  @doc """
  Validates multiple entity types at once.

  Returns `{:ok, [atom]}` if all are valid, `{:error, invalid_types}` otherwise.

  ## Examples

      iex> EntityTypeValidator.validate_multiple(["agent", "user"])
      {:ok, [:agent, :user]}

      iex> EntityTypeValidator.validate_multiple(["agent", "invalid"])
      {:error, ["invalid"]}
  """
  @spec validate_multiple([String.t()]) :: {:ok, [entity_type()]} | {:error, [String.t()]}
  def validate_multiple(entity_types) when is_list(entity_types) do
    results = Enum.map(entity_types, &validate/1)

    case Enum.split_with(results, &match?({:ok, _}, &1)) do
      {valid_results, []} ->
        atoms = Enum.map(valid_results, fn {:ok, atom} -> atom end)
        {:ok, atoms}

      {_valid, invalid_results} ->
        invalid_types =
          entity_types
          |> Enum.zip(results)
          |> Enum.filter(fn {_type, result} -> match?({:error, _}, result) end)
          |> Enum.map(fn {type, _result} -> type end)

        {:error, invalid_types}
    end
  end

  def validate_multiple(_), do: {:error, :invalid_input}
end
