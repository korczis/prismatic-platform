defmodule Prismatic.DueDiligence.SignalCollector.Adapter do
  @moduledoc """
  Behaviour contract for production Due Diligence signal-collection
  adapters.

  The default `Prismatic.DueDiligence.SignalCollector` returns degraded
  static descriptions (no real provider calls). Production adapters
  implement this behaviour, then opt in via:

      config :prismatic_core,
        due_diligence_adapter: MyApp.MyAdapter

  ## Contract

      @impl true
      def collect(ctx) do
        # ctx is the pipeline Context map (see Prismatic.DueDiligence.Context)
        # The keys an adapter typically reads:
        #   - ctx.subject       :: String.t()
        #   - ctx.subject_type  :: :company | :person | :unknown
        #   - ctx.options       :: %{sources: [atom()], depth: atom(), ...}
        #   - ctx.context_payload :: %{jurisdiction:, language:, notes:}
        #   - ctx.run_id        :: String.t()

        {:ok,
         %{
           signals: [signal_map(...)],
           sources: [source_map(...)],
           flags:   [flag_map(...)]
         }}
      end

  Returning `{:error, reason}` is permitted for catastrophic failures
  the adapter cannot recover from. The pipeline converts those to a
  degraded result with a `:collector_error` flag — adapters MUST NOT
  raise to indicate normal failure.

  ## Signal map shape

  Each entry in the returned `:signals` list MUST conform to:

      %{
        id:         String.t(),
        type:       :registry | :web | :internal | :financial |
                    :legal | :reputation | :unknown,
        label:      String.t(),
        value:      term(),
        weight:     float() in [0.0, 1.0],
        confidence: float() in [0.0, 1.0],
        source:     String.t(),
        evidence:   [map()],
        flags:      [atom()]
      }

  Adapters returning malformed signals are treated as `:error` by
  downstream stages.
  """

  @typedoc "DD pipeline context map; see `Prismatic.DueDiligence.Context.t/0`."
  @type context :: map()

  @typedoc "Collection envelope returned on success."
  @type collection :: %{
          signals: [map()],
          sources: [map()],
          flags: [map()]
        }

  @typedoc "Adapter error reason; surfaced as a degraded run with a flag."
  @type error_reason :: term()

  @callback collect(context()) :: {:ok, collection()} | {:error, error_reason()}
end
