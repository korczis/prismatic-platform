defmodule PrismaticDarkWeb.Plugs.EthicalValidation do
  @moduledoc """
  Plug for validating ethical constraints on every request.

  Ensures all requests pass ethical validation before processing.
  Redirects to ethics violation page if constraints are not met.
  """

  import Plug.Conn
  import Phoenix.Controller

  alias PrismaticDark.Ethics

  def init(opts), do: opts

  def call(conn, _opts) do
    case Ethics.validate_all_constraints() do
      :ok ->
        conn

      {:error, :ethical_violation, reason} ->
        conn
        |> put_flash(:error, "Ethical constraint violation: #{reason}")
        |> put_status(:forbidden)
        |> put_view(PrismaticDarkWeb.ErrorHTML)
        |> render("ethics_violation.html", reason: reason)
        |> halt()
    end
  end
end
