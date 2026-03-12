defmodule Prismatic.DD.SourceRegistry do
  @moduledoc """
  Registry for Due Diligence data sources with pipeline run tracking

  Manages source metadata, last run times, and pipeline coordination
  for the DD entity loading system.
  """

  @doc """
  Get last run time for DD pipeline
  """
  def get_last_run_time do
    # This would query actual pipeline run history
    # For now, return recent timestamp
    {:ok, DateTime.add(DateTime.utc_now(), -3600, :second)}
  end

  @doc """
  Get all registered DD sources
  """
  def get_all_sources do
    # This would return actual registered sources
    # For now, return representative sources
    {:ok,
     [
       %{
         name: "ForbesCz",
         type: "business_registry",
         status: "active",
         last_run: DateTime.add(DateTime.utc_now(), -1800, :second),
         entities_loaded: 1247
       },
       %{
         name: "Parliament",
         type: "government_registry",
         status: "active",
         last_run: DateTime.add(DateTime.utc_now(), -3600, :second),
         entities_loaded: 856
       },
       %{
         name: "Senate",
         type: "government_registry",
         status: "active",
         last_run: DateTime.add(DateTime.utc_now(), -7200, :second),
         entities_loaded: 234
       },
       %{
         name: "LocalGov",
         type: "municipal_registry",
         status: "active",
         last_run: DateTime.add(DateTime.utc_now(), -10800, :second),
         entities_loaded: 445
       }
     ]}
  end

  @doc """
  Update source run status
  """
  def update_source_status(source_name, status, metadata \\ %{}) do
    # This would update actual source status
    # For now, simulate successful update
    {:ok,
     %{
       source: source_name,
       status: status,
       timestamp: DateTime.utc_now(),
       metadata: metadata
     }}
  end
end
