defmodule PrismaticWeb.CzechLegal.Clients.InfoSoud do
  @moduledoc """
  InfoSoud.cz (Legal Proceedings Database) client.
  """

  require Logger

  @spec search_by_ico(String.t()) :: {:ok, list(map())} | {:error, term()}
  def search_by_ico(ico) do
    Logger.info("InfoSoud: Searching proceedings by IČO #{ico}")
    {:ok, []}
  end

  @spec search_by_person(keyword()) :: {:ok, list(map())} | {:error, term()}
  def search_by_person(_opts) do
    {:ok, []}
  end
end
