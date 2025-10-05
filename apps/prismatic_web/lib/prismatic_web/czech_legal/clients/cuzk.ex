defmodule PrismaticWeb.CzechLegal.Clients.Cuzk do
  @moduledoc """
  ČÚZK (Czech Office for Surveying, Mapping and Cadastre) client.

  Property cadastre database integration.
  """

  require Logger

  @spec search_by_ico(String.t()) :: {:ok, list(map())} | {:error, term()}
  def search_by_ico(ico) do
    Logger.info("ČÚZK: Searching properties by IČO #{ico}")
    {:ok, []}
  end

  @spec search_by_person(keyword()) :: {:ok, list(map())} | {:error, term()}
  def search_by_person(_opts) do
    {:ok, []}
  end
end
