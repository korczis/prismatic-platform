defmodule EpRun.Error do
  @moduledoc """
  Error taxonomy for the Epistemic Run system.

  Provides structured error types for consistent error handling
  across all ep_run components.
  """

  @type ep_error ::
    {:invalid, field :: atom(), reason :: term()}
    | :timeout
    | :unavailable
    | :invariant_violation
    | {:upstream, module(), term()}

  @doc """
  Creates a field validation error.

  ## Examples

      iex> EpRun.Error.invalid(:confidence, :range)
      {:invalid, :confidence, :range}
  """
  @spec invalid(atom(), term()) :: ep_error()
  def invalid(field, reason) when is_atom(field) do
    {:invalid, field, reason}
  end

  @doc """
  Creates an upstream error from another module.

  ## Examples

      iex> EpRun.Error.upstream(MyModule, {:error, :not_found})
      {:upstream, MyModule, {:error, :not_found}}
  """
  @spec upstream(module(), term()) :: ep_error()
  def upstream(module, reason) when is_atom(module) do
    {:upstream, module, reason}
  end

  @doc """
  Formats an error for human-readable display.

  ## Examples

      iex> EpRun.Error.format({:invalid, :confidence, :range})
      "Invalid field 'confidence': range"

      iex> EpRun.Error.format(:timeout)
      "Operation timed out"
  """
  @spec format(ep_error()) :: String.t()
  def format({:invalid, field, reason}) do
    "Invalid field '#{field}': #{inspect(reason)}"
  end

  @spec format(term()) :: term()
  def format(:timeout) do
    "Operation timed out"
  end

  @spec format(term()) :: term()
  def format(:unavailable) do
    "Service unavailable"
  end

  @spec format(term()) :: term()
  def format(:invariant_violation) do
    "Invariant violation detected"
  end

  @spec format(term(), term(), term()) :: term()
  def format({:upstream, module, reason}) do
    "Upstream error from #{module}: #{inspect(reason)}"
  end
end
