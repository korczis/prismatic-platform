defmodule Prismatic.AIBridge.Provider.MockOpenAITest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.HandoffProtocol
  alias Prismatic.AIBridge.ID
  alias Prismatic.AIBridge.Provider.MockOpenAI

  defp request(intent) do
    %{"intent" => intent, "handoff_id" => ID.generate(), "mission_id" => ID.generate()}
  end

  test "declares its identity and capabilities" do
    assert MockOpenAI.provider_name() == :openai_responses
    assert :analyze in MockOpenAI.capabilities()
    assert :review in MockOpenAI.capabilities()
    # It must not claim capabilities it cannot honour — the orchestrator routes
    # on these.
    refute :modify_repository in MockOpenAI.capabilities()
  end

  test "health probe reports ok and flags itself as a mock" do
    assert {:ok, %{status: :ok, mock: true}} = MockOpenAI.health([])
  end

  test "every supported intent returns a schema-valid response" do
    for intent <- ["analyze", "review", "challenge", "verify"] do
      assert {:ok, response} = MockOpenAI.execute(request(intent), [])

      assert :ok = HandoffProtocol.validate_response(response),
             "#{intent} produced a response that fails the committed schema"
    end
  end

  test "review surfaces a blocking finding" do
    # The reconciliation path in the orchestrator only exercises its escalation
    # branch when a review can actually block, so this is load-bearing.
    {:ok, response} = MockOpenAI.execute(request("review"), [])
    assert Enum.any?(response["findings"], &(&1["severity"] == "blocking"))
  end

  test "correlation identifiers are echoed back" do
    req = request("analyze")
    {:ok, response} = MockOpenAI.execute(req, [])
    assert response["handoff_id"] == req["handoff_id"]
    assert response["mission_id"] == req["mission_id"]
  end

  test "a request without an intent is rejected" do
    assert {:error, :missing_intent} = MockOpenAI.execute(%{"handoff_id" => "x"}, [])
  end
end
