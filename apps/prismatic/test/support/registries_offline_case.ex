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

  The public-register client (`Prismatic.OSINT.CzechLegal.Clients.CommercialRegister`,
  which `JusticeClient` delegates to) sends its requests through
  `Prismatic.OSINT.CzechLegal.Clients.Base`; that seam
  (`:czech_legal_req_options`) is pointed at the same stub, and the client's
  two-second pause between requests is set to zero, as is the pause between
  ISIR requests (`JusticeClient`'s `isir_rate_limit_ms`, which
  `Prismatic.OSINT.CzechLegal.Clients.ISIR` goes through too). The requests
  still take their slots in `Prismatic.OSINT.CzechLegal.Clients.RateLimiter`,
  so that limiter must be running, as it is under the application.

  The application environment is global, so modules using this template run
  with `async: false`. A module that needs another case template (for example
  `Prismatic.DataCase`) can take the same routing with
  `setup {Prismatic.Registries.OfflineCase, :route_requests_to_stub}` and
  `import Prismatic.Registries.OfflineCase, only: [stub: 1]`.
  """

  use ExUnit.CaseTemplate

  @env_key :registries_req_options
  @czech_legal_env_key :czech_legal_req_options
  @commercial_register Prismatic.OSINT.CzechLegal.Clients.CommercialRegister
  @justice_client Prismatic.Registries.JusticeClient
  @stub_name Prismatic.Registries

  using do
    quote do
      import Prismatic.Registries.OfflineCase, only: [stub: 1, redirect: 2, stub_name: 0]
    end
  end

  setup {__MODULE__, :route_requests_to_stub}

  @doc """
  Points every registry client at the `Req.Test` stub for the current test and
  restores the previous configuration when it exits. The setup of this
  template; public so a module using another case template can call it.
  """
  @spec route_requests_to_stub(map()) :: :ok
  def route_requests_to_stub(_context) do
    overrides = [plug: {Req.Test, @stub_name}, retry: false]

    restore =
      for {key, value} <- [
            {@env_key, overrides},
            {@czech_legal_env_key, overrides},
            {@commercial_register, [rate_limit_ms: 0]},
            # Merged: the rest of JusticeClient's configuration stays as it is.
            {@justice_client,
             Keyword.put(
               Application.get_env(:prismatic, @justice_client, []),
               :isir_rate_limit_ms,
               0
             )}
          ] do
        previous = Application.fetch_env(:prismatic, key)
        Application.put_env(:prismatic, key, value)
        {key, previous}
      end

    on_exit(fn ->
      for {key, previous} <- restore do
        case previous do
          {:ok, value} -> Application.put_env(:prismatic, key, value)
          :error -> Application.delete_env(:prismatic, key)
        end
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
