defmodule PrismaticWeb.UnauthorizedError do
  @moduledoc """
  Exception raised when authorization fails.

  This exception is raised by `PrismaticWeb.Security.Authorization.authorize!/3`
  when a user lacks the required permissions for an action.

  ## Fields

  - `message` - Human-readable error message
  - `plug_status` - HTTP status code (403 Forbidden)

  ## Usage

  This exception is typically caught by error handlers in:
  - Plug pipelines (returns 403 JSON response)
  - LiveView error handling (redirects to access denied page)
  - Controller error handling (renders 403 error page)

  ## Examples

      # In a plug error handler
      def handle_errors(conn, %{kind: :error, reason: %UnauthorizedError{} = error}) do
        conn
        |> put_status(403)
        |> Phoenix.Controller.json(%{error: error.message})
      end

      # In a LiveView error handler
      def handle_event(_, %{reason: %UnauthorizedError{}} = error, socket) do
        {:noreply, redirect(socket, to: "/unauthorized")}
      end
  """

  defexception [:message, plug_status: 403]

  @type t :: %__MODULE__{
          message: String.t(),
          plug_status: integer()
        }

  @impl true
  def exception(message) when is_binary(message) do
    %__MODULE__{message: message}
  end

  def exception(opts) when is_list(opts) do
    message = Keyword.get(opts, :message, "Unauthorized")
    %__MODULE__{message: message}
  end
end
