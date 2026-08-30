defmodule PrismaticAgents.Coordination.AgentBehaviourTest do
  @moduledoc """
  `doctest PrismaticAgents.Coordination.AgentBehaviour` is intentionally not
  used here. Every `iex>` example on that module's `@callback` docs (and in
  its moduledoc `## Usage` section) is written against `MyAgent`, an
  illustrative module from the moduledoc's

      defmodule MyAgent do
        @behaviour PrismaticAgents.Coordination.AgentBehaviour
        ...
      end

  block. `MyAgent` is prose, not compiled code — it never exists as a real
  module — so running those examples as doctests raises
  `UndefinedFunctionError` at test time instead of exercising any real
  behaviour. `lib/prismatic_agents/coordination/agent_behaviour.ex` is not
  editable as part of this change, so instead of doctesting illustrative
  examples we assert directly on the compiled behaviour's callback
  contract below.
  """

  use ExUnit.Case, async: true

  alias PrismaticAgents.Coordination.AgentBehaviour

  describe "behaviour contract" do
    test "declares exactly the callbacks implementers must provide" do
      # Read from the source (lib/prismatic_agents/coordination/agent_behaviour.ex):
      #   @callback capabilities() :: [capability()]
      #   @callback execute(task(), context()) :: execution_result()
      #
      # A pure @behaviour has no function bodies to call, so the only thing
      # to assert against is the compiled callback contract itself, via the
      # BEAM-generated behaviour_info/1 introspection. This would go red if
      # a callback were added, removed, renamed, or given a different arity
      # — i.e. any change to what implementers are required to provide.
      assert Enum.sort(AgentBehaviour.behaviour_info(:callbacks)) ==
               Enum.sort(capabilities: 0, execute: 2)
    end
  end
end
