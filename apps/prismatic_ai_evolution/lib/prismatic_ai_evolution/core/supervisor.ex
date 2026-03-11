defmodule PrismaticAiEvolution.Core.Supervisor do
  @moduledoc """
  Supervisor for the Core AI System components.

  Manages the fundamental AI infrastructure including language models
  and type inference engines.
  """

  use Supervisor

  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      {PrismaticAiEvolution.Core.LanguageModel, []},
      {PrismaticAiEvolution.Core.TypeInferenceEngine, []}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
