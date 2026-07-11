defmodule Prismatic.PromptLibrary.Execution.ExecutorTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Execution.Executor
  alias Prismatic.PromptLibrary.Execution.Result
  alias Prismatic.PromptLibrary.Execution.RetryPolicy
  alias Prismatic.PromptLibrary.ExecutionRequest
  alias Prismatic.PromptLibrary.ProviderResponse

  # ---------------------------------------------------------------------------
  # Self-contained provider test double.
  #
  # Defined INLINE here (not depending on the parallel providers track's
  # MockAdapter) so this file compiles and runs on its own. Its `execute/2`
  # simply delegates to a caller-supplied `:on_execute` closure passed through
  # `opts`, letting each test script success / retryable-error / permanent-error
  # / timeout / crash scenarios and observe call counts.
  # ---------------------------------------------------------------------------
  defmodule TestProviderAdapter do
    @moduledoc false
    @behaviour Prismatic.PromptLibrary.Providers.Behaviour

    @impl true
    def id, do: :test

    @impl true
    def configured?, do: true

    @impl true
    def health_check(_opts), do: {:ok, %{}}

    @impl true
    def list_models(_opts), do: {:ok, []}

    @impl true
    def capabilities(_model), do: %{}

    @impl true
    def count_tokens(_messages, _model, _opts), do: {:ok, 0}

    @impl true
    def execute(request, opts) do
      fun = Keyword.fetch!(opts, :on_execute)
      fun.(request, opts)
    end
  end

  # --- fixtures/helpers ------------------------------------------------------

  defp request(overrides \\ []) do
    base = %ExecutionRequest{
      messages: [%{role: :user, content: "ahoj"}],
      provider: :test,
      model: "test-model",
      timeout_ms: 1_000
    }

    struct!(base, overrides)
  end

  defp response(text, overrides \\ []) do
    base = %ProviderResponse{
      provider: :test,
      model: "test-model",
      raw_text: text,
      finish_reason: :stop,
      usage: %{input_tokens: 10, output_tokens: 5, total_tokens: 15},
      latency_ms: 1
    }

    struct!(base, overrides)
  end

  # A RetryPolicy with no backoff sleeps, for fast retry tests.
  defp fast_policy(max_attempts) do
    %RetryPolicy{max_attempts: max_attempts, base_backoff_ms: 0, max_backoff_ms: 0, jitter: false}
  end

  # A counting closure backed by an Agent so tests can assert call counts and
  # script per-attempt behavior.
  defp counting(fun) do
    {:ok, agent} = Agent.start_link(fn -> 0 end)

    closure = fn req, opts ->
      n = Agent.get_and_update(agent, fn c -> {c + 1, c + 1} end)
      fun.(n, req, opts)
    end

    {closure, fn -> Agent.get(agent, & &1) end}
  end

  # --- happy path ------------------------------------------------------------

  describe "execute/3 happy path" do
    test "single attempt succeeds and populates the Result" do
      on_execute = fn _req, _opts -> {:ok, response("hello")} end

      assert {:ok, %Result{} = result} =
               Executor.execute(request(), TestProviderAdapter, on_execute: on_execute)

      assert result.output == "hello"
      assert result.raw_text == "hello"
      assert result.output_valid? == true
      assert result.provider == :test
      assert result.model == "test-model"
      assert result.usage == %{input_tokens: 10, output_tokens: 5, total_tokens: 15}
      assert is_binary(result.execution_id)
      assert String.starts_with?(result.prompt_content_hash, "sha256:")
      assert %DateTime{} = result.inserted_at
      assert length(result.attempts) == 1
      assert [%{attempt: 1, outcome: :ok, error_code: nil}] = result.attempts
      # No contract -> validation is nil.
      assert result.validation == nil
    end

    test "generates a unique execution_id per call" do
      on_execute = fn _req, _opts -> {:ok, response("x")} end

      {:ok, r1} = Executor.execute(request(), TestProviderAdapter, on_execute: on_execute)
      {:ok, r2} = Executor.execute(request(), TestProviderAdapter, on_execute: on_execute)

      refute r1.execution_id == r2.execution_id
    end
  end

  # --- retries ---------------------------------------------------------------

  describe "execute/3 retry behavior" do
    test "retries a retryable error up to max_attempts then fails" do
      {closure, count} =
        counting(fn _n, _req, _opts ->
          {:error, Error.new(:rate_limited, "slow down")}
        end)

      assert {:error, %Error{code: :rate_limited}} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: closure,
                 retry_policy: fast_policy(3)
               )

      assert count.() == 3
    end

    test "succeeds on a later attempt after transient failures" do
      {closure, count} =
        counting(fn
          1, _req, _opts -> {:error, Error.new(:provider_unavailable, "cold start")}
          2, _req, _opts -> {:error, Error.new(:request_timeout, "slow")}
          3, _req, _opts -> {:ok, response("recovered")}
        end)

      assert {:ok, %Result{} = result} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: closure,
                 retry_policy: fast_policy(3)
               )

      assert result.output == "recovered"
      assert count.() == 3

      assert [
               %{attempt: 1, outcome: :error, error_code: :provider_unavailable},
               %{attempt: 2, outcome: :error, error_code: :request_timeout},
               %{attempt: 3, outcome: :ok, error_code: nil}
             ] = result.attempts
    end

    test "a non-retryable error fails immediately with only one attempt" do
      {closure, count} =
        counting(fn _n, _req, _opts ->
          {:error, Error.new(:model_not_available, "no such model")}
        end)

      assert {:error, %Error{code: :model_not_available}} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: closure,
                 retry_policy: fast_policy(3)
               )

      assert count.() == 1
    end

    test "sets retryable? on the returned error via the canonical classifier" do
      # Provider claims retryable? = true on a code that is NOT retryable; the
      # executor must overwrite it to false.
      on_execute = fn _req, _opts ->
        {:error, %Error{code: :model_not_available, retryable?: true}}
      end

      assert {:error, %Error{code: :model_not_available, retryable?: false}} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: on_execute,
                 retry_policy: fast_policy(1)
               )
    end
  end

  # --- timeout & process cleanup --------------------------------------------

  describe "execute/3 timeout handling" do
    test "produces a clean :request_timeout error and does not leak the task process" do
      test_pid = self()

      on_execute = fn _req, _opts ->
        send(test_pid, {:task_pid, self()})
        Process.sleep(5_000)
        {:ok, response("too late")}
      end

      req = request(timeout_ms: 60)

      assert {:error, %Error{code: :request_timeout} = err} =
               Executor.execute(req, TestProviderAdapter,
                 on_execute: on_execute,
                 retry_policy: fast_policy(1)
               )

      assert err.retryable? == true

      # The provider task must have been killed (Task.shutdown/2 :brutal_kill).
      task_pid =
        receive do
          {:task_pid, pid} -> pid
        after
          1_000 -> flunk("provider task never started")
        end

      refute Process.alive?(task_pid),
             "provider task #{inspect(task_pid)} leaked after timeout"
    end
  end

  # --- output contract validation -------------------------------------------

  describe "execute/3 output-contract validation" do
    test "valid JSON against a json_object contract succeeds" do
      on_execute = fn _req, _opts -> {:ok, response(~s({"answer": 42}))} end

      req = request(response_contract: %{"type" => "json_object"})

      assert {:ok, %Result{} = result} =
               Executor.execute(req, TestProviderAdapter, on_execute: on_execute)

      assert result.output == %{"answer" => 42}
      assert result.output_valid? == true
      assert result.validation == {:ok, %{"answer" => 42}}
    end

    test "invalid JSON against a json_object contract fails with :response_validation_error" do
      on_execute = fn _req, _opts -> {:ok, response("not json at all")} end

      req = request(response_contract: %{"type" => "json_object"})

      assert {:error, %Error{code: :response_validation_error} = err} =
               Executor.execute(req, TestProviderAdapter, on_execute: on_execute)

      # Contract failure is NOT a retry trigger.
      assert err.retryable? == false
      assert err.cause.code == :output_contract_error
    end

    test "a contract failure does not trigger a provider retry" do
      {closure, count} =
        counting(fn _n, _req, _opts -> {:ok, response("still not json")} end)

      req = request(response_contract: %{"type" => "json_object"})

      assert {:error, %Error{code: :response_validation_error}} =
               Executor.execute(req, TestProviderAdapter,
                 on_execute: closure,
                 retry_policy: fast_policy(3)
               )

      # Provider was called exactly once despite max_attempts: 3.
      assert count.() == 1
    end
  end

  # --- request validation ----------------------------------------------------

  describe "execute/3 request validation" do
    test "rejects a non-positive timeout_ms without calling the provider" do
      {closure, count} = counting(fn _n, _req, _opts -> {:ok, response("nope")} end)

      req = request(timeout_ms: 0)

      assert {:error, %Error{code: :invalid_request}} =
               Executor.execute(req, TestProviderAdapter, on_execute: closure)

      assert count.() == 0
    end

    test "rejects a non-positive max_output_tokens without calling the provider" do
      {closure, count} = counting(fn _n, _req, _opts -> {:ok, response("nope")} end)

      req = request(max_output_tokens: -1)

      assert {:error, %Error{code: :invalid_request}} =
               Executor.execute(req, TestProviderAdapter, on_execute: closure)

      assert count.() == 0
    end
  end

  # --- no silent fallback ----------------------------------------------------

  describe "execute/3 no silent fallback" do
    test "always returns the injected provider's error, calling nothing else" do
      {closure, count} =
        counting(fn _n, _req, _opts ->
          {:error, Error.new(:provider_error, "boom")}
        end)

      assert {:error, %Error{code: :provider_error}} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: closure,
                 retry_policy: fast_policy(2)
               )

      # Exactly max_attempts calls, all to the one injected provider. No other
      # provider is ever consulted.
      assert count.() == 2
    end

    test "a provider crash surfaces as a provider_error, not a fallback" do
      {closure, count} =
        counting(fn _n, _req, _opts -> raise "kaboom" end)

      assert {:error, %Error{code: :provider_error} = err} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: closure,
                 retry_policy: fast_policy(1)
               )

      assert err.cause != nil
      assert count.() == 1
    end
  end

  # --- telemetry -------------------------------------------------------------

  describe "execute/3 telemetry" do
    setup do
      handler_id = "executor-test-#{System.unique_integer([:positive])}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :prompt_library, :execute, :stop],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      on_exit(fn -> :telemetry.detach(handler_id) end)
      :ok
    end

    test "emits :stop with success measurements and metadata" do
      on_execute = fn _req, _opts -> {:ok, response("ok")} end

      assert {:ok, _} = Executor.execute(request(), TestProviderAdapter, on_execute: on_execute)

      assert_receive {:telemetry, [:prismatic, :prompt_library, :execute, :stop], measurements,
                      metadata}

      assert measurements.attempt_count == 1
      assert measurements.input_tokens == 10
      assert measurements.output_tokens == 5
      assert is_integer(measurements.duration)
      assert metadata.status == :ok
      assert metadata.error_code == nil
      assert metadata.provider == :test
    end

    test "emits :stop with failure metadata carrying the error code" do
      on_execute = fn _req, _opts -> {:error, Error.new(:model_not_available, "no")} end

      assert {:error, _} =
               Executor.execute(request(), TestProviderAdapter,
                 on_execute: on_execute,
                 retry_policy: fast_policy(1)
               )

      assert_receive {:telemetry, [:prismatic, :prompt_library, :execute, :stop], measurements,
                      metadata}

      assert metadata.status == :error
      assert metadata.error_code == :model_not_available
      assert measurements.attempt_count == 1
    end
  end

  # --- concurrency -----------------------------------------------------------

  describe "execute/3 concurrency" do
    test "10 concurrent executions complete independently with no state bleed" do
      results =
        1..10
        |> Task.async_stream(
          fn i ->
            on_execute = fn _req, _opts -> {:ok, response("out-#{i}")} end
            Executor.execute(request(), TestProviderAdapter, on_execute: on_execute)
          end,
          max_concurrency: 10,
          timeout: 5_000
        )
        |> Enum.map(fn {:ok, res} -> res end)

      assert length(results) == 10
      assert Enum.all?(results, &match?({:ok, %Result{}}, &1))

      outputs =
        results
        |> Enum.map(fn {:ok, r} -> r.output end)
        |> Enum.sort()

      assert outputs == Enum.sort(Enum.map(1..10, &"out-#{&1}"))

      execution_ids =
        results
        |> Enum.map(fn {:ok, r} -> r.execution_id end)
        |> Enum.uniq()

      assert length(execution_ids) == 10
    end
  end
end
