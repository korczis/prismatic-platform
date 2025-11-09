defmodule PrismaticWeb.Security.AgentStatusValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Agent Status Validation Module

  Provides secure agent status validation to prevent atom table exhaustion attacks
  from user-controlled agent status filtering parameters.

  ## Security Considerations

  Agent status parameters are user-controlled filter values that can be manipulated
  via URL parameters or form submissions. This module prevents atom table exhaustion
  by validating against a strict whitelist before atom conversion.

  ## Usage

      iex> alias PrismaticWeb.Security.AgentStatusValidator
      iex> AgentStatusValidator.validate("online")
      {:ok, :online}
      iex> AgentStatusValidator.validate("malicious_status")
      {:error, :invalid_agent_status}

  ## Valid Agent Statuses

  - **online** - Agent is active and responding
  - **offline** - Agent is not currently active
  - **error** - Agent encountered an error
  - **unknown** - Agent status cannot be determined
  - **starting** - Agent is initializing
  - **stopping** - Agent is shutting down
  - **paused** - Agent is temporarily paused
  - **maintenance** - Agent is in maintenance mode

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :agent_status_validation]`
  """

  require Logger

  # Whitelist of legitimate agent status values
  @valid_agent_statuses [
    "online",
    "offline",
    "error",
    "unknown",
    "starting",
    "stopping",
    "paused",
    "maintenance"
  ]

  @typedoc "Valid agent status atoms"
  @type agent_status ::
          :online
          | :offline
          | :error
          | :unknown
          | :starting
          | :stopping
          | :paused
          | :maintenance

  @doc """
  Validates an agent status string and safely converts to atom.

  Returns `{:ok, atom}` for valid statuses, `{:error, :invalid_agent_status}` otherwise.

  ## Examples

      iex> AgentStatusValidator.validate("online")
      {:ok, :online}

      iex> AgentStatusValidator.validate("malicious_input")
      {:error, :invalid_agent_status}
  """
  @spec validate(String.t()) :: {:ok, agent_status()} | {:error, :invalid_agent_status}
  def validate(status_string) when is_binary(status_string) do
    if status_string in @valid_agent_statuses do
      # Safe to convert - status is whitelisted
      atom = String.to_atom(status_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :agent_status_validation],
        %{count: 1},
        %{status: status_string, result: :valid}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown status types
      Logger.warning(
        "SECURITY: Invalid agent status validation attempted",
        status: status_string,
        valid_statuses: @valid_agent_statuses
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :agent_status_validation],
        %{count: 1},
        %{status: status_string, result: :invalid, severity: :warning}
      )

      {:error, :invalid_agent_status}
    end
  end

  def validate(_), do: {:error, :invalid_agent_status}

  @doc """
  Returns the list of valid agent status types.

  ## Examples

      iex> AgentStatusValidator.valid_types()
      ["online", "offline", "error", ...]
  """
  @spec valid_types() :: [String.t()]
  def valid_types, do: @valid_agent_statuses

  @doc """
  Validates an agent status with fallback to default.

  Returns the validated atom for valid statuses, or the default atom for invalid ones.

  ## Examples

      iex> AgentStatusValidator.validate_with_fallback("online", :unknown)
      :online

      iex> AgentStatusValidator.validate_with_fallback("invalid", :unknown)
      :unknown
  """
  @spec validate_with_fallback(String.t(), agent_status()) :: agent_status()
  def validate_with_fallback(status_string, default_status)
      when is_binary(status_string) and is_atom(default_status) do
    case validate(status_string) do
      {:ok, status_atom} -> status_atom
      {:error, :invalid_agent_status} -> default_status
    end
  end

  def validate_with_fallback(_, default_status) when is_atom(default_status), do: default_status

  @doc """
  Validates multiple agent statuses at once.

  Returns `{:ok, [atom]}` if all are valid, `{:error, invalid_statuses}` otherwise.

  ## Examples

      iex> AgentStatusValidator.validate_multiple(["online", "offline"])
      {:ok, [:online, :offline]}

      iex> AgentStatusValidator.validate_multiple(["online", "invalid"])
      {:error, ["invalid"]}
  """
  @spec validate_multiple([String.t()]) :: {:ok, [agent_status()]} | {:error, [String.t()]}
  def validate_multiple(status_strings) when is_list(status_strings) do
    results = Enum.map(status_strings, &validate/1)

    case Enum.split_with(results, &match?({:ok, _}, &1)) do
      {valid_results, []} ->
        atoms = Enum.map(valid_results, fn {:ok, atom} -> atom end)
        {:ok, atoms}

      {_valid, _invalid_results} ->
        invalid_statuses =
          status_strings
          |> Enum.zip(results)
          |> Enum.filter(fn {_status, result} -> match?({:error, _}, result) end)
          |> Enum.map(fn {status, _result} -> status end)

        {:error, invalid_statuses}
    end
  end

  def validate_multiple(_), do: {:error, :invalid_input}
end
