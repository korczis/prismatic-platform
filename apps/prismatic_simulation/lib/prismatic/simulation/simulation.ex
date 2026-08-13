defmodule Prismatic.Simulation.Simulation do
  @moduledoc """
  Metadata describing one deterministic simulation timeline.

  This struct records **provenance and reproducibility** inputs — the scenario
  module, its configuration, the seed, lifecycle status and branch lineage — so
  that a timeline can be fully reconstructed from its event history plus this
  metadata, independently of any snapshot.

  Persistence timestamps (`inserted_at`/`updated_at`) are metadata only and are
  never used as simulation (logical) time.
  """

  @schema_version 1

  @type status :: :initialized | :running | :paused | :completed | :failed

  @type t :: %__MODULE__{
          id: String.t(),
          scenario_id: term(),
          scenario: module(),
          config: map(),
          seed: integer(),
          parent_simulation_id: String.t() | nil,
          forked_at_sequence: non_neg_integer() | nil,
          status: status(),
          code_version: String.t(),
          schema_version: pos_integer(),
          current_sequence: non_neg_integer(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @enforce_keys [:id, :scenario, :seed]
  defstruct id: nil,
            scenario_id: nil,
            scenario: nil,
            config: %{},
            seed: 0,
            parent_simulation_id: nil,
            forked_at_sequence: nil,
            status: :initialized,
            code_version: "0.1.0",
            schema_version: @schema_version,
            current_sequence: 0,
            inserted_at: nil,
            updated_at: nil

  @doc "The simulation-metadata schema version."
  @spec schema_version() :: pos_integer()
  def schema_version, do: @schema_version
end
