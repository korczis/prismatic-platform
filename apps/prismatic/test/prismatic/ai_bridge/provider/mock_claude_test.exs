defmodule Prismatic.AIBridge.Provider.MockClaudeTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.HandoffProtocol
  alias Prismatic.AIBridge.ID
  alias Prismatic.AIBridge.Provider.MockClaude

  defp request(intent, attrs \\ %{}) do
    Map.merge(
      %{"intent" => intent, "handoff_id" => ID.generate(), "mission_id" => ID.generate()},
      attrs
    )
  end

  test "declares its identity and capabilities" do
    assert MockClaude.provider_name() == :claude_code
    assert :implement in MockClaude.capabilities()
    assert :modify_repository in MockClaude.capabilities()
  end

  test "health probe reports ok and flags itself as a mock" do
    assert {:ok, %{status: :ok, mock: true}} = MockClaude.health([])
  end

  test "every supported intent returns a schema-valid response" do
    for intent <- ["implement", "reconcile", "continue", "summarize"] do
      assert {:ok, response} = MockClaude.execute(request(intent), [])

      assert :ok = HandoffProtocol.validate_response(response),
             "#{intent} produced a response that fails the committed schema"
    end
  end

  test "implement produces a patch artifact and an implementation claim" do
    {:ok, response} = MockClaude.execute(request("implement"), [])
    assert [%{"kind" => "patch"}] = response["artifacts"]
    assert [%{"statement" => _}] = response["claims"]
    assert response["status"] == "completed"
  end

  test "fail_first_attempt fails attempt 1 and succeeds on the retry" do
    # This is what lets the orchestrator's retry path be exercised without a
    # real, flaky provider.
    assert {:ok, first} =
             MockClaude.execute(request("implement", %{"attempt" => 1}), fail_first_attempt: true)

    assert first["status"] == "failed"

    assert {:ok, second} =
             MockClaude.execute(request("implement", %{"attempt" => 2}), fail_first_attempt: true)

    assert second["status"] == "completed"
  end

  test "without the failure option the first attempt already succeeds" do
    assert {:ok, response} = MockClaude.execute(request("implement", %{"attempt" => 1}), [])
    assert response["status"] == "completed"
  end

  test "a request without an intent is rejected" do
    assert {:error, :missing_intent} = MockClaude.execute(%{"handoff_id" => "x"}, [])
  end
end
