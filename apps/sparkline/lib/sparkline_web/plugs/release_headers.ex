defmodule SparklineWeb.Plugs.ReleaseHeaders do
  @moduledoc """
  Adds release identification headers to all responses.

  Adds X-Release-SHA header for deployment verification and debugging.
  Falls back to application version if RELEASE_SHA env var not available.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    conn
    |> put_resp_header("x-release-sha", get_release_sha())
  end

  @doc """
  Get the release SHA from environment or fallback to application version.
  """
  def get_release_sha do
    case System.get_env("RELEASE_SHA") do
      nil ->
        # Fallback to application version
        case Application.spec(:sparkline, :vsn) do
          nil -> "unknown"
          vsn -> List.to_string(vsn)
        end

      sha ->
        sha
    end
  end
end
