defmodule Prismatic.Milestones.Telemetry do
  @moduledoc """
  Telemetry events for the milestone execution protocol.

  Events follow the platform convention `[:prismatic, <domain>, <event>]`:

    * `[:prismatic, :milestones, :validate, :start | :stop | :exception]`
    * `[:prismatic, :milestones, :sync, :start | :stop | :exception]`
    * `[:prismatic, :milestones, :reconcile, :start | :stop | :exception]`
    * `[:prismatic, :milestones, :projection, :op]` — one per GitLab operation

  Metadata carries identifiers and counts only; never issue bodies or tokens.
  """

  @prefix [:prismatic, :milestones]

  @doc """
  Event names emitted by this domain.

      iex> length(Prismatic.Milestones.Telemetry.events())
      10
      iex> [:prismatic, :milestones, :sync, :stop] in Prismatic.Milestones.Telemetry.events()
      true
  """
  @spec events() :: [[atom()]]
  def events do
    spans =
      for name <- [:validate, :sync, :reconcile],
          suffix <- [:start, :stop, :exception],
          do: @prefix ++ [name, suffix]

    spans ++ [@prefix ++ [:projection, :op]]
  end

  @doc """
  Wraps `fun` in a telemetry span. `fun` must return `{result, extra_metadata}`.

  ## Examples

      iex> Prismatic.Milestones.Telemetry.span(:validate, %{key: "k"}, fn -> {:done, %{count: 1}} end)
      :done

  """
  @spec span(atom(), map(), (-> {term(), map()})) :: term()
  def span(name, metadata, fun) when is_atom(name) and is_map(metadata) and is_function(fun, 0) do
    :telemetry.span(@prefix ++ [name], metadata, fn ->
      {result, extra} = fun.()
      {result, Map.merge(metadata, extra)}
    end)
  end

  @doc "Emits a single projection operation event."
  @spec projection_op(atom(), map()) :: :ok
  def projection_op(op, metadata) when is_atom(op) and is_map(metadata) do
    :telemetry.execute(@prefix ++ [:projection, :op], %{count: 1}, Map.put(metadata, :op, op))
  end
end
