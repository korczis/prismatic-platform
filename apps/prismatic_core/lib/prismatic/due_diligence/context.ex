defmodule Prismatic.DueDiligence.Context do
  @moduledoc """
  Pipeline-internal context map carried between DD pipeline stages.

  Not part of the public API. The shape is stable for stages but
  callers receive only the assembled report from
  `Prismatic.DueDiligence.run/1`.
  """

  @type t :: %{
          required(:run_id) => String.t(),
          required(:input) => map(),
          required(:started_at) => DateTime.t(),
          required(:stage) => atom(),
          required(:stage_outputs) => map(),
          required(:signals) => [map()],
          required(:sources) => [map()],
          required(:flags) => [map()],
          required(:reasoning) => [map()],
          optional(:subject) => String.t(),
          optional(:subject_type) => atom(),
          optional(:options) => map(),
          optional(:context_payload) => map(),
          optional(:features) => map(),
          optional(:risk) => map(),
          optional(:confidence) => map()
        }

  @doc "Construct a fresh pipeline context from caller input."
  @spec new(map()) :: t()
  def new(input) when is_map(input) do
    %{
      run_id: generate_run_id(),
      input: input,
      started_at: DateTime.utc_now(),
      stage: :pending,
      stage_outputs: %{},
      signals: [],
      sources: [],
      flags: [],
      reasoning: []
    }
  end

  @doc "Mark the currently-executing stage."
  @spec put_stage(t(), atom()) :: t()
  def put_stage(ctx, stage) when is_atom(stage), do: Map.put(ctx, :stage, stage)

  @doc "Record per-stage output for the `raw.stage_outputs` slot."
  @spec put_stage_output(t(), atom(), map()) :: t()
  def put_stage_output(ctx, stage, output) do
    Map.update(ctx, :stage_outputs, %{stage => output}, &Map.put(&1, stage, output))
  end

  @doc "Append flags, ignoring nil entries."
  @spec merge_flags(t(), [map()]) :: t()
  def merge_flags(ctx, flags) when is_list(flags) do
    additions = Enum.reject(flags, &is_nil/1)
    Map.update(ctx, :flags, additions, fn existing -> existing ++ additions end)
  end

  defp generate_run_id do
    "dd-" <>
      (16
       |> :crypto.strong_rand_bytes()
       |> Base.url_encode64(padding: false))
  end
end
