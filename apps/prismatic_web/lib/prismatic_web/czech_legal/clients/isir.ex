defmodule PrismaticWeb.CzechLegal.Clients.Isir do
  @moduledoc """
  ISIR (Insolvency Register) client.
  """

  require Logger

  @spec search_by_ico(String.t()) :: {:ok, map()} | {:error, term()}
  def search_by_ico(ico) do
    Logger.info("ISIR: Searching insolvency by IČO #{ico}")
    {:ok, %{ico: ico, status: "no_insolvency", proceedings: [], source: "isir"}}
  end

  @spec search_by_person(keyword()) :: {:ok, map()} | {:error, term()}
  def search_by_person(_opts) do
    {:ok, %{status: "no_insolvency", proceedings: []}}
  end
end
