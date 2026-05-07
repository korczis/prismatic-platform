defmodule Prismatic.Observability.RequestIdHeaderPlug do
  @moduledoc """
  Late-pipeline plug that copies `Logger.metadata[:request_id]` (set
  upstream by `Plug.RequestId`) into the `x-request-id` response
  header.

  Mount AFTER `Plug.RequestId` and before `Plug.Telemetry` in every
  endpoint.ex pipeline so that:

    1. `Plug.RequestId` writes the id into Logger metadata.
    2. This plug registers a `before_send` callback so the header is
       set on the final response — clients can echo it back when
       reporting incidents.
    3. `Plug.Telemetry`'s `:stop` event sees the final response.

  No-op if the metadata is missing or the header is already set.
  """

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    Plug.Conn.register_before_send(conn, &copy_request_id_to_response/1)
  end

  defp copy_request_id_to_response(conn) do
    case Logger.metadata()[:request_id] do
      id when is_binary(id) -> put_header_if_missing(conn, "x-request-id", id)
      _ -> conn
    end
  end

  defp put_header_if_missing(conn, name, value) do
    case Plug.Conn.get_resp_header(conn, name) do
      [] -> Plug.Conn.put_resp_header(conn, name, value)
      _ -> conn
    end
  end
end
