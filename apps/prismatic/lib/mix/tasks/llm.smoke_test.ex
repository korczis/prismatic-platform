defmodule Mix.Tasks.Llm.SmokeTest do
  @moduledoc """
  Run an end-to-end smoke test against local LLM providers.

  Sends a simple "Hello" prompt to the first available local provider
  (Ollama by default) and reports success or failure with latency.
  Does not require API keys for remote providers.

  ## Usage

      mix llm.smoke_test

  ## Exit Codes

    * `0` - Smoke test passed
    * `1` - Smoke test failed (no local provider available or request failed)

  ## Behavior

  1. Discovers healthy local providers (ollama, llm_cpp, lm_studio)
  2. Selects the first healthy local provider
  3. Sends "Hello" via the provider's chat endpoint
  4. Reports response snippet, latency, and pass/fail status
  """

  @shortdoc "Run LLM smoke test against local providers"

  use Mix.Task

  alias Prismatic.LLM.{Capabilities, Config, Health}

  @local_providers [:ollama, :llm_cpp, :lm_studio]

  @impl Mix.Task
  @spec run(term()) :: :ok
  def run(_args) do
    Mix.Task.run("app.start")

    shell = Mix.shell()
    shell.info("\nLLM Smoke Test")
    shell.info(String.duplicate("=", 40))

    config = Config.load()

    case find_local_provider(config) do
      {:ok, provider_id, module} ->
        run_smoke_test(shell, provider_id, module)

      :none ->
        shell.error("\nNo healthy local provider found.")
        shell.error("Checked: #{Enum.join(@local_providers, ", ")}")
        shell.error("Ensure at least one local LLM server is running.")
        exit({:shutdown, 1})
    end
  end

  @spec find_local_provider(Config.t()) :: {:ok, atom(), module()} | :none
  defp find_local_provider(config) do
    priorities = Config.effective_priorities(config)
    health_results = Health.check_all()

    local_ordered =
      priorities
      |> Enum.filter(&(&1 in @local_providers))
      |> Kernel.++(
        @local_providers
        |> Enum.reject(&(&1 in priorities))
      )
      |> Enum.uniq()

    Enum.reduce_while(local_ordered, :none, fn provider_id, _acc ->
      health_map = Map.get(health_results, provider_id, %{status: :unknown})
      healthy = Map.get(health_map, :status) == :healthy

      if healthy do
        case Health.provider_module(provider_id) do
          {:ok, module} -> {:halt, {:ok, provider_id, module}}
          _ -> {:cont, :none}
        end
      else
        {:cont, :none}
      end
    end)
  end

  @spec run_smoke_test(module(), atom(), module()) :: :ok
  defp run_smoke_test(shell, provider_id, module) do
    provider_name = provider_id |> Atom.to_string() |> String.upcase()
    shell.info("\nProvider: #{provider_name}")

    cap_set = Capabilities.for_provider(provider_id)
    shell.info("Privacy:  #{cap_set.privacy_class}")
    shell.info("Cost:     #{cap_set.cost_class}")
    shell.info("")
    shell.info("Sending: \"Hello\"")
    shell.info("")

    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        messages = [%{role: "user", content: "Hello"}]

        cond do
          function_exported?(module, :chat, 3) ->
            module.chat(messages, %{}, [])

          function_exported?(module, :chat, 2) ->
            module.chat(messages, %{})

          function_exported?(module, :chat, 1) ->
            module.chat(messages)

          true ->
            {:error, :chat_not_implemented}
        end
      rescue
        e -> {:error, Exception.message(e)}
      end

    latency = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, response} when is_binary(response) ->
        report_success(shell, provider_name, response, latency)

      {:ok, %{content: content}} when is_binary(content) ->
        report_success(shell, provider_name, content, latency)

      {:ok, other} ->
        content = extract_content(other)
        report_success(shell, provider_name, content, latency)

      {:error, reason} ->
        report_failure(shell, provider_name, reason, latency)
    end
  end

  @spec extract_content(term()) :: String.t()
  defp extract_content(response) when is_binary(response), do: response
  defp extract_content(%{content: c}) when is_binary(c), do: c
  defp extract_content(%{"content" => c}) when is_binary(c), do: c

  defp extract_content(%{"message" => %{"content" => c}}) when is_binary(c), do: c

  defp extract_content(other), do: inspect(other, limit: 200)

  @spec report_success(module(), String.t(), String.t(), integer()) :: :ok
  defp report_success(shell, provider_name, response, latency) do
    snippet =
      response
      |> String.trim()
      |> String.slice(0, 200)

    shell.info(
      IO.ANSI.green() <>
        "PASS" <>
        IO.ANSI.reset() <>
        " - #{provider_name} responded in #{latency}ms"
    )

    shell.info("")
    shell.info("  Response: #{snippet}")

    if String.length(response) > 200 do
      shell.info("  ... (#{String.length(response)} chars total)")
    end

    shell.info("")
    :ok
  end

  @spec report_failure(module(), String.t(), term(), integer()) :: :ok
  defp report_failure(shell, provider_name, reason, latency) do
    reason_str =
      case reason do
        msg when is_binary(msg) -> msg
        atom when is_atom(atom) -> Atom.to_string(atom)
        tuple when is_tuple(tuple) -> inspect(tuple)
        other -> inspect(other)
      end

    shell.error("\nFAIL - #{provider_name} failed after #{latency}ms")

    shell.error("  Reason: #{reason_str}")
    shell.info("")
    exit({:shutdown, 1})
  end
end
