defmodule PrismaticWeb.Security.GraphEntityTypeValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Graph Entity Type Validation Module

  Provides secure graph entity type validation to prevent atom table exhaustion attacks
  from user-controlled graph navigation and expansion parameters.

  ## Security Considerations

  Graph entity types are user-controlled parameters in link analysis and network visualization.
  This module prevents atom table exhaustion by validating against a strict whitelist before
  atom conversion.

  ## Usage

      iex> alias PrismaticWeb.Security.GraphEntityTypeValidator
      iex> GraphEntityTypeValidator.validate("person")
      {:ok, :person}
      iex> GraphEntityTypeValidator.validate("malicious_type")
      {:error, :invalid_graph_entity_type}

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :graph_entity_type_validation]`
  """

  require Logger

  # Whitelist of legitimate graph entity types used in link analysis.
  # This list should be updated when new legitimate entity types are added.
  @valid_graph_entity_types [
    "person",
    "org",
    "organization",
    "domain",
    "ip",
    "email",
    "phone",
    "address",
    "document",
    "transaction",
    "event",
    "location"
  ]

  @typedoc "Valid graph entity type atoms"
  @type graph_entity_type ::
          :person
          | :org
          | :organization
          | :domain
          | :ip
          | :email
          | :phone
          | :address
          | :document
          | :transaction
          | :event
          | :location

  @doc """
  Validates a graph entity type string and safely converts to atom.

  Returns `{:ok, atom}` for valid entity types, `{:error, :invalid_graph_entity_type}` otherwise.

  ## Examples

      iex> GraphEntityTypeValidator.validate("person")
      {:ok, :person}

      iex> GraphEntityTypeValidator.validate("malicious_input")
      {:error, :invalid_graph_entity_type}
  """
  @spec validate(String.t()) :: {:ok, graph_entity_type()} | {:error, :invalid_graph_entity_type}
  def validate(entity_type_string) when is_binary(entity_type_string) do
    if entity_type_string in @valid_graph_entity_types do
      # Safe to convert - entity type is whitelisted
      # Use String.to_atom/1 for whitelisted values only (bounded atom creation)
      atom = String.to_atom(entity_type_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :graph_entity_type_validation],
        %{count: 1},
        %{entity_type: entity_type_string, result: :valid}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown entity types
      Logger.warning(
        "SECURITY: Invalid graph entity type validation attempted",
        entity_type: entity_type_string,
        valid_types: @valid_graph_entity_types
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :graph_entity_type_validation],
        %{count: 1},
        %{entity_type: entity_type_string, result: :invalid, severity: :warning}
      )

      {:error, :invalid_graph_entity_type}
    end
  end

  def validate(_), do: {:error, :invalid_graph_entity_type}

  @doc """
  Returns the list of valid graph entity types.

  ## Examples

      iex> GraphEntityTypeValidator.valid_types()
      ["person", "org", "organization", ...]
  """
  @spec valid_types() :: [String.t()]
  def valid_types, do: @valid_graph_entity_types

  @doc """
  Validates a graph entity type with fallback to default.

  Returns the validated atom for valid entity types, or the default atom for invalid ones.

  ## Examples

      iex> GraphEntityTypeValidator.validate_with_fallback("person", :unknown)
      :person

      iex> GraphEntityTypeValidator.validate_with_fallback("invalid", :unknown)
      :unknown
  """
  @spec validate_with_fallback(String.t(), graph_entity_type()) :: graph_entity_type()
  def validate_with_fallback(entity_type_string, default_type)
      when is_binary(entity_type_string) and is_atom(default_type) do
    case validate(entity_type_string) do
      {:ok, type_atom} -> type_atom
      {:error, :invalid_graph_entity_type} -> default_type
    end
  end

  def validate_with_fallback(_, default_type) when is_atom(default_type), do: default_type
end
