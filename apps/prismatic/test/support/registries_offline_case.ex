defmodule Prismatic.Registries.OfflineCase do
  @moduledoc """
  Case template for registry-client tests that must never open a socket.

  Every `Req` call made by `Prismatic.Registries.AresClient`, `CuzkClient` and
  `JusticeClient` goes through `Prismatic.Registries.ReqOptions.merge/1`; this
  template points that seam at a `Req.Test` stub named `Prismatic.Registries`
  for the duration of each test and restores the previous configuration
  afterwards. Tests then register a plug with `stub/1` and assert on the
  `Plug.Conn` they receive (method, path, body) while answering with fixture
  HTML or JSON.

  The application environment is global, so modules using this template run
  with `async: false`.
  """

  use ExUnit.CaseTemplate

  @env_key :registries_req_options
  @stub_name Prismatic.Registries

  using do
    quote do
      import Prismatic.Registries.OfflineCase, only: [stub: 1, redirect: 2, stub_name: 0]
    end
  end

  setup do
    previous = Application.get_env(:prismatic, @env_key)

    Application.put_env(:prismatic, @env_key,
      plug: {Req.Test, @stub_name},
      retry: false
    )

    on_exit(fn ->
      if previous do
        Application.put_env(:prismatic, @env_key, previous)
      else
        Application.delete_env(:prismatic, @env_key)
      end
    end)

    :ok
  end

  @doc "The `Req.Test` stub name every registry client request is routed to."
  @spec stub_name() :: atom()
  def stub_name, do: @stub_name

  @doc "Registers `plug` (a `Plug.Conn` -> `Plug.Conn` function) as the answer to every registry request."
  @spec stub((Plug.Conn.t() -> Plug.Conn.t())) :: :ok
  def stub(plug) when is_function(plug, 1), do: Req.Test.stub(@stub_name, plug)

  @doc "Answers `conn` with an HTTP redirect (`status`) to `location` and an empty body."
  @spec redirect(Plug.Conn.t(), String.t()) :: Plug.Conn.t()
  def redirect(conn, location) when is_binary(location) do
    conn
    |> Plug.Conn.put_resp_header("location", location)
    |> Plug.Conn.send_resp(302, "")
  end
end
