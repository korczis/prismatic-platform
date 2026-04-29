defmodule PrismaticFlatzone.Client.HttpBehaviour do
  @moduledoc """
  Behaviour pro GraphQL HTTP transport.

  Default implementace `PrismaticFlatzone.Client.HttpDefault` posílá `Req.post`
  s Bearer JWT headerem. Test implementace `PrismaticFlatzone.Client.HttpMock`
  vrací deterministické fixtures bez síťového volání.

  Implementace se vybírá z konfigurace:

      config :prismatic_flatzone, :http_client, PrismaticFlatzone.Client.HttpMock
  """

  @type query :: String.t()
  @type variables :: map()
  @type opts :: keyword()
  @type response :: {:ok, map()} | {:error, term()}

  @doc """
  Pošle GraphQL query přes HTTP POST. `opts` může obsahovat `:token`,
  `:timeout_ms`, `:base_url` (přepisují konfigurační default).
  """
  @callback post_graphql(query(), variables(), opts()) :: response()

  @doc "Vrátí nakonfigurovaný HTTP klient module."
  @spec impl() :: module()
  def impl do
    Application.get_env(
      :prismatic_flatzone,
      :http_client,
      PrismaticFlatzone.Client.HttpDefault
    )
  end
end
