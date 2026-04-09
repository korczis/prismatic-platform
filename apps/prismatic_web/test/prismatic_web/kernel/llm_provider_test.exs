defmodule PrismaticWeb.Kernel.LLMProviderTest do
  @moduledoc """
  Regression tests for `PrismaticWeb.Kernel.LLMProvider` configuration
  validation.

  These tests pin the contract that `check_backend_config/1` and the
  `check_*_config/0` family must return `:missing` / `{:error,
  :missing_api_key}` whenever the configured API key is one of the dev
  placeholder values from `config/dev.exs` (e.g.
  `"test-gemini-key-for-development"`).

  Without this guard the LLM status panel reports every provider as
  configured even when the developer has not set the corresponding
  env var, because the dev fallback makes the value truthy.
  """

  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Kernel.LLMProvider

  describe "module sanity" do
    test "module is defined" do
      assert Code.ensure_loaded?(LLMProvider)
    end

    test "exposes get_llm_metrics/0" do
      assert function_exported?(LLMProvider, :get_llm_metrics, 0)
    end
  end

  describe "config validation: placeholder rejection" do
    @placeholders [
      {"test-gemini-key-for-development", :gemini},
      {"sk-ant-test-key-for-development", :anthropic},
      {"gsk_test-groq-key-for-development", :groq},
      {"test-mistral-key-for-development", :mistral},
      {"test-together-key-for-development", :together},
      {"changeme", :openai},
      {"***REMOVED***", :openai},
      {"", :gemini}
    ]

    for {placeholder, provider} <- @placeholders do
      @tag placeholder: placeholder, provider: provider
      test "rejects placeholder #{inspect(placeholder)} for #{provider}" do
        provider = unquote(provider)
        placeholder = unquote(placeholder)

        with_provider_config(provider, [api_key: placeholder, base_url: "https://example"], fn ->
          status = backend_status(provider)

          assert status == :missing,
                 "Expected #{provider} to report :missing for placeholder #{inspect(placeholder)}, " <>
                   "got #{inspect(status)}"
        end)
      end
    end

    test "accepts a real-looking API key for :gemini" do
      with_provider_config(
        :gemini,
        [api_key: "AIzaSyDoqExample0000000000000000000000000", base_url: "https://example"],
        fn -> assert backend_status(:gemini) == :configured end
      )
    end

    test "accepts a real-looking sk-ant- key (NOT sk-ant-test-)" do
      with_provider_config(
        :anthropic,
        [api_key: "sk-ant-api03-real-looking-value-1234567890abcdef", base_url: "https://example"],
        fn -> assert backend_status(:anthropic) == :configured end
      )
    end

    test "rejects nil api_key" do
      with_provider_config(:gemini, [api_key: nil, base_url: "https://example"], fn ->
        assert backend_status(:gemini) == :missing
      end)
    end

    test "ollama still reports :configured when only base_url is set (no api_key required)" do
      with_provider_config(:ollama, [base_url: "http://localhost:11434"], fn ->
        assert backend_status(:ollama) == :configured
      end)
    end
  end

  ## -- Helpers ----------------------------------------------------------------

  # check_backend_config/1 is exposed @doc false specifically for these
  # regression tests — see the doc comment on the function for context.
  defp backend_status(provider), do: LLMProvider.check_backend_config(provider)

  # Temporarily install a config for one provider, run the function, then
  # restore the previous value. We use put_env/get_env directly because the
  # production code reads via Application.get_env at call time.
  defp with_provider_config(provider, config, fun) do
    previous = Application.get_env(:prismatic_web, provider)
    Application.put_env(:prismatic_web, provider, config)

    try do
      fun.()
    after
      if previous == nil do
        Application.delete_env(:prismatic_web, provider)
      else
        Application.put_env(:prismatic_web, provider, previous)
      end
    end
  end
end
