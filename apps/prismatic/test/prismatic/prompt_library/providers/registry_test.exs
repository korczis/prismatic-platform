defmodule Prismatic.PromptLibrary.Providers.RegistryTest do
  # async: false — mutates the shared ANTHROPIC_API_KEY env var and the
  # :prompt_library_mock_health application env to exercise configured?/health.
  use ExUnit.Case, async: false

  alias Prismatic.PromptLibrary.Error
  alias Prismatic.PromptLibrary.Providers.MockAdapter
  alias Prismatic.PromptLibrary.Providers.Registry

  describe "adapter_for/1" do
    test "resolves every known provider to its adapter module" do
      assert {:ok, Prismatic.PromptLibrary.Providers.AnthropicAdapter} =
               Registry.adapter_for(:anthropic)

      assert {:ok, Prismatic.PromptLibrary.Providers.OpenAIAdapter} =
               Registry.adapter_for(:openai)

      assert {:ok, Prismatic.PromptLibrary.Providers.OllamaAdapter} =
               Registry.adapter_for(:ollama)

      assert {:ok, Prismatic.PromptLibrary.Providers.LMStudioAdapter} =
               Registry.adapter_for(:lm_studio)

      assert {:ok, MockAdapter} = Registry.adapter_for(:mock)
    end

    test "returns a :provider_not_configured Error for an unknown provider" do
      assert {:error, %Error{code: :provider_not_configured}} =
               Registry.adapter_for(:does_not_exist)
    end

    test "returns an Error (never raises / never fabricates a module) for a non-atom input" do
      assert {:error, %Error{code: :provider_not_configured}} =
               Registry.adapter_for("anthropic")
    end
  end

  describe "list_providers/0" do
    test "lists exactly the five registered providers" do
      assert Enum.sort(Registry.list_providers()) ==
               Enum.sort([:anthropic, :openai, :ollama, :lm_studio, :mock])
    end
  end

  describe "list_configured/0" do
    test "always includes :mock (configured? == true)" do
      assert :mock in Registry.list_configured()
    end

    test "reflects an adapter's configured?/0 — anthropic appears only when its key is set" do
      original = System.get_env("ANTHROPIC_API_KEY")

      try do
        System.delete_env("ANTHROPIC_API_KEY")
        refute :anthropic in Registry.list_configured()

        System.put_env("ANTHROPIC_API_KEY", "sk-test-not-a-real-key")
        assert :anthropic in Registry.list_configured()
      after
        restore_env("ANTHROPIC_API_KEY", original)
      end
    end
  end

  describe "health_report/0" do
    test "reports a status for each configured provider (mock is always present)" do
      report = Registry.health_report()

      assert is_map(report)
      assert Map.has_key?(report, :mock)
      assert report[:mock][:status] == :ok
    end

    test "does not crash when one adapter's health check returns an error" do
      original = Application.get_env(:prismatic, :prompt_library_mock_health)

      try do
        Application.put_env(:prismatic, :prompt_library_mock_health, :error)

        report = Registry.health_report()

        assert is_map(report)
        assert report[:mock][:status] == :error
      after
        restore_app_env(:prismatic, :prompt_library_mock_health, original)
      end
    end
  end

  defp restore_env(key, nil), do: System.delete_env(key)
  defp restore_env(key, value), do: System.put_env(key, value)

  defp restore_app_env(app, key, nil), do: Application.delete_env(app, key)
  defp restore_app_env(app, key, value), do: Application.put_env(app, key, value)
end
