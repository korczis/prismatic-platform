defmodule PrismaticWeb.DD.Cases.Helpers.TabUtils do
  @moduledoc """
  Pure URL/parameter parsing + status workflow utilities for the DD
  Cases LiveView.

    * `parse_tab_param/1` — validate `?tab=...` query param against the
      whitelist of known tabs.
    * `parse_case_status/1` — coerce a status string into the canonical
      atom or `nil`.
    * `next_status/1` — workflow successor (`:draft` → `:active` →
      `:review` → `:closed`).
    * `status_label/1` — delegates to `PrismaticDd.Case.status_label/1`
      so call sites can stay independent of the upstream module name.
    * `status_index/1` — position of a status atom in the canonical
      `@status_workflow` list (used by the workflow progress bar).

  Extracted from `PrismaticWeb.DD.CasesLiveNew` (Phase 2). Pure
  functions only — no socket coupling.
  """

  alias PrismaticDd.Case

  @valid_tabs ~w(overview entities graph readme agents timeline investigations)a
  @status_workflow [:draft, :active, :review, :closed]

  @doc "Canonical workflow order, low → high."
  @spec status_workflow() :: [atom()]
  def status_workflow, do: @status_workflow

  @doc "Whitelist of known tab atoms."
  @spec valid_tabs() :: [atom()]
  def valid_tabs, do: @valid_tabs

  @spec parse_tab_param(any()) :: atom()
  def parse_tab_param(tab_str) when is_binary(tab_str) do
    tab_atom = String.to_existing_atom(tab_str)
    if tab_atom in @valid_tabs, do: tab_atom, else: :overview
  rescue
    ArgumentError -> :overview
  end

  def parse_tab_param(_), do: :overview

  @spec parse_case_status(any()) :: atom() | nil
  def parse_case_status("draft"), do: :draft
  def parse_case_status("active"), do: :active
  def parse_case_status("review"), do: :review
  def parse_case_status("closed"), do: :closed
  def parse_case_status(_), do: nil

  @spec next_status(atom()) :: atom() | nil
  def next_status(:draft), do: :active
  def next_status(:active), do: :review
  def next_status(:review), do: :closed
  def next_status(_), do: nil

  @spec status_label(atom()) :: String.t()
  def status_label(status), do: Case.status_label(status)

  @spec status_index(atom()) :: non_neg_integer()
  def status_index(status), do: Enum.find_index(@status_workflow, &(&1 == status)) || 0
end
