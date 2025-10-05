defmodule PrismaticWeb.CzechLegal.Clients.Rzp do
  @moduledoc """
  RŽP (Trade Licensing Register) client.
  """

  require Logger

  @spec get_trade_licenses(String.t()) :: {:ok, map()} | {:error, term()}
  def get_trade_licenses(ico) do
    Logger.info("RŽP: Fetching trade licenses for IČO #{ico}")
    {:ok, %{ico: ico, licenses: [], source: "rzp"}}
  end
end
