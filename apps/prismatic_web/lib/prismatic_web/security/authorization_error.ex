defmodule PrismaticWeb.Security.AuthorizationError do
  defexception [:message, :action, :resource]

  @impl true
  def exception(opts) do
    action = Keyword.get(opts, :action)
    resource = Keyword.get(opts, :resource)
    message = "Unauthorized: #{action} on #{inspect(resource)}"
    %__MODULE__{message: message, action: action, resource: resource}
  end
end
