defmodule PrismaticWeb.DD.Cases.Queries do
  @moduledoc """
  Data queries for the DD Cases LiveView. Wraps `PrismaticDd.*` calls
  with safe defaults so the LiveView mount/handle_params path stays
  resilient against transient persistence failures.

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  alias PrismaticDd.Case
  alias PrismaticWeb.DD.Cases.Helpers.Formatting

  require Logger

  @spec build_timeline(map()) :: [map()]
  def build_timeline(case_data) do
    created_entry = %{
      type: :created,
      label: "Case created",
      description: "Case \"#{case_data.name}\" was created.",
      timestamp: Formatting.format_date(case_data.created_at),
      sort_key: case_data.created_at
    }

    entity_entries =
      Enum.map(case_data.entity_ids, fn entity_id ->
        {entity_name, entity_type} =
          case PrismaticDd.get_entity(entity_id) do
            {:ok, entity} -> {entity.name, entity.type}
            _ -> {entity_id, :unknown}
          end

        %{
          type: :entity_added,
          label: "Entity added",
          description: "#{entity_name} (#{entity_type})",
          timestamp: Formatting.format_date(case_data.updated_at),
          sort_key: case_data.updated_at
        }
      end)

    notes_entry =
      if case_data.notes == "" do
        []
      else
        preview =
          case_data.notes
          |> String.slice(0, 120)
          |> then(fn s ->
            if String.length(case_data.notes) > 120, do: s <> "...", else: s
          end)

        [
          %{
            type: :note,
            label: "Note added",
            description: preview,
            timestamp: Formatting.format_date(case_data.updated_at),
            sort_key: case_data.updated_at
          }
        ]
      end

    status_entry = %{
      type: :status,
      label: "Current status",
      description: "#{Case.status_label(case_data.status)} | Risk: #{Case.risk_label(case_data.risk_level)}",
      timestamp: Formatting.format_date(case_data.updated_at),
      sort_key: case_data.updated_at
    }

    [created_entry | entity_entries ++ notes_entry ++ [status_entry]]
  end

  @spec load_case_investigations(String.t()) :: [map()]
  def load_case_investigations(case_id) do
    PrismaticDd.Persistence.list_investigations_for_case(case_id)
  rescue
    # ZERO:RESCUE_OK — defensive guard against transient persistence outages
    # so the case detail mount never crashes.
    e in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error] ->
      Logger.warning("[CasesLiveNew] Failed to load investigations: #{inspect(e)}")
      []
  end

  @spec case_page_title(map(), atom()) :: String.t()
  def case_page_title(case_data, :overview), do: "#{case_data.name} - Due Diligence"
  def case_page_title(case_data, :entities), do: "Entities - #{case_data.name} - DD"
  def case_page_title(case_data, :graph), do: "Relationship Graph - #{case_data.name} - DD"
  def case_page_title(case_data, :readme), do: "README - #{case_data.name} - DD"
  def case_page_title(case_data, :agents), do: "AGENTS - #{case_data.name} - DD"
  def case_page_title(case_data, :timeline), do: "Timeline - #{case_data.name} - DD"
  def case_page_title(case_data, _), do: "#{case_data.name} - Due Diligence"

  @spec case_og_description(map(), [map()], any()) :: String.t()
  def case_og_description(case_data, entities, _tab) do
    entity_count = length(entities)
    persons = Enum.count(entities, &(&1.type == :person))
    companies = Enum.count(entities, &(&1.type == :company))
    status = Case.status_label(case_data.status)
    risk = Case.risk_label(case_data.risk_level)

    "Due Diligence: #{case_data.name}. #{entity_count} entities " <>
      "(#{persons} persons, #{companies} companies). Status: #{status}, Risk: #{risk}."
  end
end
