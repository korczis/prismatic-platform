defmodule PrismaticWeb.Security.AuthorizationError do
  @moduledoc """
  Exception raised when a user is not authorized to perform an action.
  """

  defexception [:message, :action, :resource]

  @impl true
  @spec exception(term()) :: term()
  def exception(opts) do
    action = Keyword.get(opts, :action, "unknown")
    resource = Keyword.get(opts, :resource, "unknown")

    message = "Not authorized to perform action '#{action}' on resource '#{inspect(resource)}'"

    %__MODULE__{
      message: message,
      action: action,
      resource: resource
    }
  end
end
