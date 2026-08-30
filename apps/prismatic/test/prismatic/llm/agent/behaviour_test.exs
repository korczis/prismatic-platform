defmodule Prismatic.LLM.Agent.BehaviourTest do
  @moduledoc """
  Contract tests for the agent behaviour.

  This file was a generated stub — the malformed module name
  `Prismatic.Llm.Agent.BehaviourTest` (note `Llm`, while the behaviour is `LLM`),
  a `doctest`, and a "# Add your tests here" placeholder. The behaviour's
  `## Examples` blocks illustrate a hypothetical `MyAgent` against an unbound
  `agent` variable, so the doctest could not compile and nothing in this file ever
  ran. Those examples are now plain illustrative blocks.

  A behaviour declares an interface and defines no functions, so what is worth
  testing is the interface itself: that every callback an implementer is expected
  to provide is actually declared, with the arity implementers are written
  against. `behaviour_info(:callbacks)` is the compiler's own record of that, so
  these assertions fail if a callback is renamed, dropped, or changes arity.
  """

  use ExUnit.Case, async: true

  @moduletag :unit

  @behaviour_module Prismatic.LLM.Agent.Behaviour

  # The lifecycle an implementing agent must provide, as documented in the module.
  @required_callbacks [
    {:init, 1},
    {:send_message, 4},
    {:stream_message, 4},
    {:get_conversation, 2},
    {:list_conversations, 1},
    {:clear_conversation, 2},
    {:delete_conversation, 2},
    {:get_stats, 1},
    {:reset_stats, 1},
    {:before_turn, 2},
    {:after_turn, 2},
    {:on_error, 2},
    {:terminate, 2}
  ]

  describe "callback contract" do
    test "the module is loadable and declares callbacks" do
      assert Code.ensure_loaded?(@behaviour_module)

      assert function_exported?(@behaviour_module, :behaviour_info, 1),
             "#{inspect(@behaviour_module)} does not declare any callbacks"
    end

    test "every documented callback is declared with the expected arity" do
      declared = MapSet.new(@behaviour_module.behaviour_info(:callbacks))

      missing = Enum.reject(@required_callbacks, &MapSet.member?(declared, &1))

      assert missing == [],
             "callbacks documented for implementers but not declared: #{inspect(missing)}"
    end

    test "no callback has been added without being covered here" do
      # Keeps this list honest: a new callback that implementers must provide
      # should be reflected above rather than silently widening the interface.
      declared = @behaviour_module.behaviour_info(:callbacks)
      extra = declared -- @required_callbacks

      assert extra == [],
             "undocumented callbacks added to the behaviour: #{inspect(extra)}"
    end

    test "the behaviour defines no functions of its own" do
      # If this ever fails the module has grown an implementation, and a doctest
      # would then be meaningful again — see the moduledoc.
      functions =
        @behaviour_module.module_info(:exports)
        |> Enum.reject(fn {name, _arity} ->
          name in [:behaviour_info, :module_info, :__info__]
        end)

      assert functions == [],
             "behaviour unexpectedly defines functions: #{inspect(functions)}"
    end
  end
end
