defmodule PrismaticApi.Security.AuthorizationError do
  @moduledoc """
  Exception raised when authorization fails.

  Contains details about the denied resource and action for debugging
  and audit logging purposes.
  """

  defexception [:message, :resource, :action]

  @impl true
  def message(%{message: message}), do: message
end
