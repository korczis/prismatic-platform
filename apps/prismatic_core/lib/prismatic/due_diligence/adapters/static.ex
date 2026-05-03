defmodule Prismatic.DueDiligence.Adapters.Static do
  @moduledoc """
  A concrete `SignalCollector.Adapter` returning a hardcoded fixture
  set. Intended for development, demos, and tests where a deterministic
  non-degraded DD report is required.

  ## Usage

      # config/dev.exs or config/test.exs
      config :prismatic_core,
        due_diligence_adapter: Prismatic.DueDiligence.Adapters.Static

  Then `Prismatic.DueDiligence.run/1` returns a `:completed` (or
  `:degraded` per evidence) report instead of the default empty
  envelope.

  This is **not** a production adapter. Real adapters call OSINT
  providers, sanctions lists, or internal stores via
  `PrismaticOsintCore.Behaviours.Provider` etc. This module's only
  job is to demonstrate the @behaviour contract concretely.
  """

  @behaviour Prismatic.DueDiligence.SignalCollector.Adapter

  @impl true
  def collect(%{subject: subject} = _ctx) when is_binary(subject) do
    {:ok,
     %{
       signals: [
         %{
           id: "static-registry-1",
           type: :registry,
           label: "Subject found in static registry fixture",
           value: subject,
           weight: 0.6,
           confidence: 0.7,
           source: "static_adapter",
           evidence: [%{kind: :fixture, ref: "static://registry/#{subject}"}],
           flags: [:positive]
         },
         %{
           id: "static-reputation-1",
           type: :reputation,
           label: "No adverse reputation hits in fixture",
           value: nil,
           weight: 0.3,
           confidence: 0.5,
           source: "static_adapter",
           evidence: [],
           flags: []
         }
       ],
       sources: [
         %{
           name: "static_registry",
           type: :registry,
           status: :ok,
           evidence_count: 1
         },
         %{
           name: "static_reputation",
           type: :reputation,
           status: :ok,
           evidence_count: 0
         }
       ],
       flags: []
     }}
  end

  def collect(_ctx) do
    {:error, :missing_subject}
  end
end
