defmodule Prismatic.PromptLibrary.Providers.MockAdapterTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.Providers.MockAdapter
  alias Prismatic.PromptLibrary.ProviderResponse

  defp request(overrides \\ []) do
    base = %ExecutionRequest{
      messages: [%{role: :user, content: "ahoj"}],
      provider: :mock,
      model: "mock-model-1"
    }

    struct(base, overrides)
  end

  describe "behaviour surface" do
    test "id/0 is :mock and configured?/0 is always true" do
      assert MockAdapter.id() == :mock
      assert MockAdapter.configured?() == true
    end

    test "count_tokens/3 returns a chars/4 estimate" do
      messages = [%{role: :user, content: String.duplicate("x", 40)}]
      assert {:ok, 10} = MockAdapter.count_tokens(messages, "mock-model-1", [])
    end
  end

  describe "execute/2 default response" do
    test "is deterministic for the same request" do
      req = request()

      assert {:ok, %ProviderResponse{} = a} = MockAdapter.execute(req)
      assert {:ok, %ProviderResponse{} = b} = MockAdapter.execute(req)

      assert a.provider == :mock
      assert a.raw_text == b.raw_text
      assert a.model == "mock-model-1"
      assert a.finish_reason == :stop
      assert a.raw_text =~ "ahoj"
    end
  end

  describe "execute/2 scripting" do
    test "a :script function fully determines the result" do
      scripted =
        {:ok,
         %ProviderResponse{
           provider: :mock,
           model: "scripted",
           raw_text: "SCRIPTED",
           finish_reason: :stop,
           usage: %{input_tokens: 1, output_tokens: 2, total_tokens: 3},
           latency_ms: 0
         }}

      script = fn %ExecutionRequest{} -> scripted end

      assert ^scripted = MockAdapter.execute(request(), script: script)
    end

    test "a :script function may return an error" do
      err = Error.new(:provider_error, "boom")
      script = fn _ -> {:error, err} end

      assert {:error, ^err} = MockAdapter.execute(request(), script: script)
    end

    test "a permanent :error is always returned" do
      assert {:error, %Error{code: :rate_limited}} =
               MockAdapter.execute(request(), error: :rate_limited)
    end

    test ":fail_times fails N transient attempts then succeeds" do
      {:ok, agent} = MockAdapter.start_history_agent()
      opts = [fail_times: 2, history_agent: agent]

      assert {:error, %Error{code: :provider_unavailable, retryable?: true}} =
               MockAdapter.execute(request(), opts)

      assert {:error, %Error{code: :provider_unavailable}} =
               MockAdapter.execute(request(), opts)

      assert {:ok, %ProviderResponse{}} = MockAdapter.execute(request(), opts)
    end
  end

  describe "invocation history" do
    test "accumulates requests in call order" do
      {:ok, agent} = MockAdapter.start_history_agent()

      r1 = request(model: "m1")
      r2 = request(model: "m2")

      MockAdapter.execute(r1, history_agent: agent)
      MockAdapter.execute(r2, history_agent: agent)

      history = MockAdapter.history(agent)
      assert length(history) == 2
      assert Enum.map(history, & &1.model) == ["m1", "m2"]
    end
  end

  describe "latency injection" do
    test ":latency_ms actually delays the response" do
      started = System.monotonic_time(:millisecond)
      assert {:ok, %ProviderResponse{}} = MockAdapter.execute(request(), latency_ms: 40)
      elapsed = System.monotonic_time(:millisecond) - started

      assert elapsed >= 35
    end
  end

  describe "health_check/1 test hook" do
    test "reports :ok by default and :error when the app-env flag is set" do
      original = Application.get_env(:prismatic, :prompt_library_mock_health)

      try do
        Application.delete_env(:prismatic, :prompt_library_mock_health)
        assert {:ok, %{status: :ok}} = MockAdapter.health_check([])

        Application.put_env(:prismatic, :prompt_library_mock_health, :error)
        assert {:error, :simulated_mock_error} = MockAdapter.health_check([])
      after
        case original do
          nil -> Application.delete_env(:prismatic, :prompt_library_mock_health)
          value -> Application.put_env(:prismatic, :prompt_library_mock_health, value)
        end
      end
    end
  end

  # A scalar generator yielding mixed, often type-invalid, values.
  defp scalar do
    StreamData.one_of([
      StreamData.integer(),
      StreamData.boolean(),
      StreamData.constant(nil),
      StreamData.float(),
      StreamData.string(:alphanumeric),
      StreamData.atom(:alphanumeric)
    ])
  end

  # Messages: sometimes a well-formed list, sometimes garbage of the wrong shape.
  defp messages_gen do
    valid =
      StreamData.list_of(
        StreamData.fixed_map(%{
          role: StreamData.member_of([:system, :developer, :user, :assistant]),
          content: StreamData.string(:printable)
        }),
        max_length: 4
      )

    StreamData.one_of([valid, scalar(), StreamData.list_of(scalar(), max_length: 3)])
  end

  describe "execute/2 never raises for malformed input (property)" do
    property "always returns {:ok, ProviderResponse} or {:error, Error}, never crashes" do
      check all(
              messages <- messages_gen(),
              provider <- scalar(),
              model <- scalar(),
              temperature <- scalar(),
              max_output_tokens <- scalar(),
              max_runs: 200
            ) do
        req = %ExecutionRequest{
          messages: messages,
          provider: provider,
          model: model,
          temperature: temperature,
          max_output_tokens: max_output_tokens
        }

        case MockAdapter.execute(req) do
          {:ok, %ProviderResponse{}} -> :ok
          {:error, %Error{}} -> :ok
          other -> flunk("unexpected return: #{inspect(other)}")
        end
      end
    end
  end
end
