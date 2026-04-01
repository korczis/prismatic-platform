defmodule Prismatic.LLM.CapabilitiesTest do
  use ExUnit.Case, async: true

  alias Prismatic.LLM.Capabilities
  alias Prismatic.LLM.Capabilities.Set

  describe "for_provider/1" do
    test "returns correct capabilities for :ollama" do
      caps = Capabilities.for_provider(:ollama)

      assert %Set{} = caps
      assert caps.provider == :ollama
      assert caps.cost_class == :free
      assert caps.privacy_class == :local_only
      assert caps.trust_class == :full
      assert MapSet.member?(caps.capabilities, :chat_completion)
      assert MapSet.member?(caps.capabilities, :streaming)
      assert MapSet.member?(caps.capabilities, :embeddings)
      assert MapSet.member?(caps.capabilities, :local)
      assert MapSet.member?(caps.capabilities, :fast_draft)
      assert caps.max_context_tokens == 128_000
    end

    test "returns correct capabilities for :anthropic" do
      caps = Capabilities.for_provider(:anthropic)

      assert caps.provider == :anthropic
      assert caps.cost_class == :premium
      assert caps.privacy_class == :cloud
      assert MapSet.member?(caps.capabilities, :chat_completion)
      assert MapSet.member?(caps.capabilities, :tool_use)
      assert MapSet.member?(caps.capabilities, :vision)
      assert MapSet.member?(caps.capabilities, :high_reasoning)
      assert MapSet.member?(caps.capabilities, :code_review)
      assert MapSet.member?(caps.capabilities, :long_context)
      assert MapSet.member?(caps.capabilities, :remote)
      assert caps.max_context_tokens == 200_000
    end

    test "returns correct capabilities for :openai" do
      caps = Capabilities.for_provider(:openai)

      assert caps.provider == :openai
      assert caps.cost_class == :premium
      assert caps.privacy_class == :cloud
      assert MapSet.member?(caps.capabilities, :embeddings)
      assert MapSet.member?(caps.capabilities, :tool_use)
      assert MapSet.member?(caps.capabilities, :remote)
      assert caps.max_output_tokens == 16_384
    end

    test "returns correct capabilities for :llm_cpp" do
      caps = Capabilities.for_provider(:llm_cpp)

      assert caps.provider == :llm_cpp
      assert caps.cost_class == :free
      assert caps.privacy_class == :local_only
      assert MapSet.member?(caps.capabilities, :local)
      assert MapSet.member?(caps.capabilities, :fast_draft)
      refute MapSet.member?(caps.capabilities, :embeddings)
    end

    test "returns correct capabilities for :lm_studio" do
      caps = Capabilities.for_provider(:lm_studio)

      assert caps.provider == :lm_studio
      assert caps.cost_class == :free
      assert caps.privacy_class == :local_only
      assert MapSet.member?(caps.capabilities, :json_mode)
    end

    test "returns minimal capabilities for unknown provider" do
      caps = Capabilities.for_provider(:unknown_provider)

      assert %Set{} = caps
      assert MapSet.member?(caps.capabilities, :chat_completion)
      assert MapSet.size(caps.capabilities) == 1
    end
  end

  describe "satisfies?/2" do
    test "returns true when all required capabilities are present" do
      caps = Capabilities.for_provider(:anthropic)
      required = MapSet.new([:chat_completion, :tool_use])

      assert Capabilities.satisfies?(caps, required)
    end

    test "returns false when a required capability is missing" do
      caps = Capabilities.for_provider(:ollama)
      required = MapSet.new([:chat_completion, :tool_use])

      refute Capabilities.satisfies?(caps, required)
    end

    test "returns true for empty requirements" do
      caps = Capabilities.for_provider(:ollama)

      assert Capabilities.satisfies?(caps, MapSet.new())
    end

    test "works with MapSet as required capabilities" do
      caps = Capabilities.for_provider(:openai)
      required = MapSet.new([:chat_completion, :streaming, :embeddings])

      assert Capabilities.satisfies?(caps, required)
    end

    test "returns false when required capability not in set" do
      caps = Capabilities.for_provider(:llm_cpp)
      required = MapSet.new([:embeddings])

      refute Capabilities.satisfies?(caps, required)
    end

    test "checks single capability" do
      caps = Capabilities.for_provider(:anthropic)
      required = MapSet.new([:vision])

      assert Capabilities.satisfies?(caps, required)
    end
  end

  describe "satisfies_privacy?/2" do
    test "local_only satisfies any privacy requirement" do
      local_caps = Capabilities.for_provider(:ollama)

      assert Capabilities.satisfies_privacy?(local_caps, :local_only)
      assert Capabilities.satisfies_privacy?(local_caps, :encrypted)
      assert Capabilities.satisfies_privacy?(local_caps, :cloud)
    end

    test "cloud only satisfies cloud requirement" do
      cloud_caps = Capabilities.for_provider(:anthropic)

      assert Capabilities.satisfies_privacy?(cloud_caps, :cloud)
      refute Capabilities.satisfies_privacy?(cloud_caps, :local_only)
      refute Capabilities.satisfies_privacy?(cloud_caps, :encrypted)
    end

    test "encrypted satisfies encrypted and cloud but not local_only" do
      encrypted_set = %Set{privacy_class: :encrypted}

      assert Capabilities.satisfies_privacy?(encrypted_set, :encrypted)
      assert Capabilities.satisfies_privacy?(encrypted_set, :cloud)
      refute Capabilities.satisfies_privacy?(encrypted_set, :local_only)
    end
  end

  describe "local_providers/0" do
    test "returns list of local providers" do
      providers = Capabilities.local_providers()

      assert is_list(providers)
      assert :ollama in providers
      assert :llm_cpp in providers
      assert :lm_studio in providers
      refute :anthropic in providers
      refute :openai in providers
    end

    test "returns exactly 3 local providers" do
      assert length(Capabilities.local_providers()) == 3
    end
  end

  describe "remote_providers/0" do
    test "returns list of remote providers" do
      providers = Capabilities.remote_providers()

      assert is_list(providers)
      assert :anthropic in providers
      assert :openai in providers
      refute :ollama in providers
    end

    test "returns exactly 2 remote providers" do
      assert length(Capabilities.remote_providers()) == 2
    end
  end
end
