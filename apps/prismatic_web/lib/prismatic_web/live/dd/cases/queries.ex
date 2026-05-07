defmodule PrismaticWeb.DD.Cases.Queries do
  @moduledoc """
  Data queries for the DD Cases LiveView. Wraps `PrismaticDd.*` calls
  with safe defaults so the LiveView mount/handle_params path stays
  resilient against transient persistence failures.

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 3).
  """

  import Phoenix.Component, only: [assign: 3]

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

  @doc """
  Loads cases from `PrismaticDd` honoring `socket.assigns.search_query` /
  `:filter_status`, then sorts by `:sort_by` / `:sort_dir`. Returns the
  socket with `:cases` assigned. Defensive — failures yield an empty
  list.
  """
  @spec load_cases(Phoenix.LiveView.Socket.t()) :: Phoenix.LiveView.Socket.t()
  def load_cases(socket) do
    cases =
      try do
        if socket.assigns.search_query == "" do
          PrismaticDd.list_cases(socket.assigns.filter_status)
        else
          PrismaticDd.search_cases(socket.assigns.search_query)
        end
      rescue
        # ZERO:RESCUE_OK — degrade list view to empty rather than crash mount.
        e in [MatchError, ArgumentError, RuntimeError, ErlangError] ->
          Logger.warning("[DD] Failed to load cases: #{Exception.message(e)}")
          []
      end

    sort_by = socket.assigns.sort_by
    sort_dir = socket.assigns.sort_dir

    cases =
      Enum.sort_by(
        cases,
        fn c ->
          case sort_by do
            :name -> String.downcase(c.name)
            :status -> to_string(c.status)
            :risk_level -> risk_order(c.risk_level)
            :updated_at -> c.updated_at
            _ -> c.updated_at
          end
        end,
        if(sort_dir == :asc, do: :asc, else: :desc)
      )

    assign(socket, :cases, cases)
  end

  @spec risk_order(atom()) :: 0..4
  def risk_order(:unknown), do: 0
  def risk_order(:low), do: 1
  def risk_order(:medium), do: 2
  def risk_order(:high), do: 3
  def risk_order(:critical), do: 4
  def risk_order(_), do: 0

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
