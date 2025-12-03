defmodule PrismaticWeb.Plugs.RawBodyParser do
  @moduledoc """
  Plug to capture raw request body for Stripe webhook signature verification.

  Stripe webhooks require the raw body content to verify the webhook signature.
  This plug captures the raw body before it's parsed and stores it in conn.assigns.

  ## Usage

      plug PrismaticWeb.Plugs.RawBodyParser when action in [:webhook]

  The raw body will be available in `conn.assigns.raw_body`.
  """

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, _opts) do
    {:ok, body, conn} = Plug.Conn.read_body(conn)
    Plug.Conn.assign(conn, :raw_body, body)
  end
end
