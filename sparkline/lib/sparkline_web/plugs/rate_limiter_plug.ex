defmodule SparklineWeb.Plugs.RateLimiterPlug do
  @moduledoc """
  Rate limiting plug for API endpoints.
  """
  import Plug.Conn
  import Phoenix.Controller, only: [json: 2]
  alias Sparkline.Auth.RateLimiter

  def init(opts), do: opts

  def call(conn, _opts) do
    identifier = get_identifier(conn)

    case RateLimiter.check(identifier) do
      {:ok, _} ->
        conn

      {:error, :rate_limited, retry_after} ->
        conn
        |> put_status(429)
        |> put_resp_header("retry-after", to_string(retry_after))
        |> put_resp_header("x-rate-limit-limit", to_string(RateLimiter.limit()))
        |> put_resp_header("x-rate-limit-remaining", "0")
        |> put_resp_header(
          "x-rate-limit-reset",
          to_string(System.system_time(:second) + retry_after)
        )
        |> json(%{
          error: "Too Many Requests",
          message: "Rate limit exceeded. Please try again later",
          retry_after: retry_after
        })
        |> halt()
    end
  end

  defp get_identifier(conn) do
    # Try to get user ID from JWT, fallback to API key, then IP address
    cond do
      user = Guardian.Plug.current_resource(conn) ->
        "user:#{user.id}"

      api_key = conn.assigns[:api_key] ->
        "api_key:#{api_key.id}"

      true ->
        ip = get_ip_address(conn)
        "ip:#{ip}"
    end
  end

  defp get_ip_address(conn) do
    forwarded_for = get_req_header(conn, "x-forwarded-for")

    case forwarded_for do
      [h | _] -> h |> String.split(",") |> List.first() |> String.trim()
      [] -> to_string(:inet.ntoa(conn.remote_ip))
    end
  end
end
