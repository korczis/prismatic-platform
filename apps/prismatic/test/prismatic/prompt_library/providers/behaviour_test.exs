defmodule Prismatic.PromptLibrary.Providers.BehaviourTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Providers.Behaviour

  @expected_callbacks [
    id: 0,
    configured?: 0,
    health_check: 1,
    list_models: 1,
    capabilities: 1,
    execute: 2,
    count_tokens: 3
  ]

  test "declares exactly the documented callback contract" do
    callbacks = Behaviour.behaviour_info(:callbacks)

    for {name, arity} <- @expected_callbacks do
      assert {name, arity} in callbacks,
             "expected #{inspect(Behaviour)} to declare @callback #{name}/#{arity}"
    end

    assert length(callbacks) == length(@expected_callbacks)
  end

  defmodule ConformingAdapter do
    @behaviour Prismatic.PromptLibrary.Providers.Behaviour

    @impl true
    def id, do: :conforming_test_adapter

    @impl true
    def configured?, do: true

    @impl true
    def health_check(_opts), do: {:ok, %{status: :ok}}

    @impl true
    def list_models(_opts), do: {:ok, []}

    @impl true
    def capabilities(_model), do: %{}

    @impl true
    def execute(_request, _opts) do
      {:ok,
       %Prismatic.PromptLibrary.ProviderResponse{
         provider: :conforming_test_adapter,
         model: "test",
         raw_text: "ok",
         finish_reason: :stop,
         usage: %{input_tokens: 1, output_tokens: 1, total_tokens: 2},
         latency_ms: 1
       }}
    end

    @impl true
    def count_tokens(_messages, _model, _opts), do: {:ok, 0}
  end

  test "a conforming module compiles and satisfies the contract" do
    assert ConformingAdapter.id() == :conforming_test_adapter
    assert ConformingAdapter.configured?() == true
    assert {:ok, _} = ConformingAdapter.health_check([])
    assert {:ok, %Prismatic.PromptLibrary.ProviderResponse{}} = ConformingAdapter.execute(%{}, [])
  end
end
