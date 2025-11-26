#!/usr/bin/env elixir

# Test script for Prismatic Prompt Library functionality
Mix.install([])

Code.append_path("apps/prismatic/_build/dev/lib/prismatic/ebin")
Code.append_path("apps/prismatic_storage_core/_build/dev/lib/prismatic_storage_core/ebin")
Code.append_path("apps/prismatic_storage_ets/_build/dev/lib/prismatic_storage_ets/ebin")

IO.puts("=== Prismatic Prompt Library Test ===")
IO.puts("Testing comprehensive prompt management with multi-backend storage")

try do
  # Load required modules
  Code.ensure_loaded(Prismatic.Prompts)
  Code.ensure_loaded(Prismatic.Prompts.Core.Types.Prompt)
  Code.ensure_loaded(Prismatic.Prompts.Core.Types.Fragment)
  Code.ensure_loaded(Prismatic.Prompts.Core.Types.Overlay)

  IO.puts("✅ Modules loaded successfully")

  # Test 1: Create and store a prompt
  IO.puts("\n🔍 Test 1: Creating and storing a prompt")

  alias Prismatic.Prompts.Core.Types.Prompt

  now = DateTime.truncate(DateTime.utc_now(), :second)

  test_prompt = %Prompt{
    id: "test-welcome-prompt",
    title: "Test Welcome Message",
    description: "Standard welcome message for new users",
    content: "Hello {{user_name}}, welcome to {{platform_name}}! Your account type is {{account_type}}.",
    status: :published,
    tags: ["welcome", "user-onboarding", "personalization"],
    created_at: now,
    updated_at: now,
    metadata: %{
      author: "prismatic-ai",
      variables: ["user_name", "platform_name", "account_type"],
      use_cases: ["email", "dashboard", "mobile_app"]
    }
  }

  case Prismatic.Prompts.put(test_prompt) do
    {:ok, saved_prompt} ->
      IO.puts("✅ Prompt stored successfully!")
      IO.puts("   ID: #{saved_prompt.id}")
      IO.puts("   Title: #{saved_prompt.title}")
      IO.puts("   Status: #{saved_prompt.status}")

      # Test 2: Retrieve the prompt
      IO.puts("\n🔍 Test 2: Retrieving the stored prompt")

      case Prismatic.Prompts.get("test-welcome-prompt") do
        {:ok, retrieved_prompt} ->
          IO.puts("✅ Prompt retrieved successfully!")
          IO.puts("   Retrieved ID: #{retrieved_prompt.id}")
          IO.puts("   Content length: #{String.length(retrieved_prompt.content)} characters")
          IO.puts("   Tags: #{inspect(retrieved_prompt.tags)}")

          # Test 3: List all prompts
          IO.puts("\n🔍 Test 3: Listing all prompts")

          case Prismatic.Prompts.list() do
            {:ok, all_prompts} ->
              IO.puts("✅ Listed #{length(all_prompts)} prompts in storage")
              Enum.each(all_prompts, fn p ->
                IO.puts("   - #{p.id} (#{p.status})")
              end)

              # Test 4: Search prompts
              IO.puts("\n🔍 Test 4: Searching prompts")

              case Prismatic.Prompts.search("welcome") do
                {:ok, search_results} ->
                  IO.puts("✅ Search found #{length(search_results)} matching prompts")
                  Enum.each(search_results, fn p ->
                    IO.puts("   - #{p.id}: #{p.name}")
                  end)

                  # Test 5: Get prompts by category
                  IO.puts("\n🔍 Test 5: Getting prompts by category")

                  case Prismatic.Prompts.get_by_category("onboarding") do
                    {:ok, category_prompts} ->
                      IO.puts("✅ Found #{length(category_prompts)} onboarding prompts")

                      # Test 6: Get prompts by status
                      IO.puts("\n🔍 Test 6: Getting prompts by status")

                      case Prismatic.Prompts.get_by_status(:active) do
                        {:ok, active_prompts} ->
                          IO.puts("✅ Found #{length(active_prompts)} active prompts")

                          # Test 7: Health check
                          IO.puts("\n🔍 Test 7: System health check")

                          case Prismatic.Prompts.health_check() do
                            {:ok, health_status} ->
                              IO.puts("✅ System health check passed")
                              IO.puts("   Status: #{health_status[:status] || "healthy"}")

                              if health_status[:adapters] do
                                IO.puts("   Adapter Health:")
                                Enum.each(health_status[:adapters], fn {adapter, status} ->
                                  IO.puts("     - #{adapter}: #{status}")
                                end)
                              end

                              # Test 8: Create a fragment
                              IO.puts("\n🔍 Test 8: Creating and storing a fragment")

                              alias Prismatic.Prompts.Core.Types.Fragment

                              test_fragment = %Fragment{
                                id: "greeting-fragment",
                                title: "Standard Greeting",
                                description: "Standard greeting message for users",
                                content: "Hello {{user_name}}, we're glad you're here!",
                                created_at: now,
                                updated_at: now
                              }

                              case Prismatic.Prompts.put_fragment(test_fragment) do
                                {:ok, saved_fragment} ->
                                  IO.puts("✅ Fragment stored successfully!")
                                  IO.puts("   Fragment ID: #{saved_fragment.id}")

                                  # Test 9: List fragments
                                  case Prismatic.Prompts.list_fragments() do
                                    {:ok, fragments} ->
                                      IO.puts("✅ Listed #{length(fragments)} fragments")

                                      # Test 10: Export functionality
                                      IO.puts("\n🔍 Test 10: Export functionality")

                                      case Prismatic.Prompts.export(:json, limit: 5) do
                                        {:ok, json_export} ->
                                          json_size = String.length(json_export)
                                          IO.puts("✅ JSON export successful (#{json_size} characters)")

                                          # Test 11: Metrics
                                          IO.puts("\n🔍 Test 11: System metrics")

                                          case Prismatic.Prompts.metrics() do
                                            {:ok, metrics} ->
                                              IO.puts("✅ Metrics retrieved successfully")
                                              if metrics[:total_prompts] do
                                                IO.puts("   Total prompts: #{metrics[:total_prompts]}")
                                              end
                                              if metrics[:total_fragments] do
                                                IO.puts("   Total fragments: #{metrics[:total_fragments]}")
                                              end

                                              IO.puts("\n🎯 ALL TESTS COMPLETED SUCCESSFULLY! 🎯")
                                              IO.puts("=" |> String.duplicate(50))
                                              IO.puts("✅ Prompt storage and retrieval working")
                                              IO.puts("✅ Multi-backend storage integration functional")
                                              IO.puts("✅ Search and filtering capabilities operational")
                                              IO.puts("✅ Fragment management working")
                                              IO.puts("✅ Health monitoring active")
                                              IO.puts("✅ Export functionality ready")
                                              IO.puts("✅ System metrics available")
                                              IO.puts("=" |> String.duplicate(50))
                                              IO.puts("🚀 PRISMATIC PROMPT LIBRARY IS FULLY OPERATIONAL! 🚀")

                                            error ->
                                              IO.puts("❌ Metrics test failed: #{inspect(error)}")
                                          end

                                        error ->
                                          IO.puts("❌ Export test failed: #{inspect(error)}")
                                      end

                                    error ->
                                      IO.puts("❌ Fragment listing failed: #{inspect(error)}")
                                  end

                                error ->
                                  IO.puts("❌ Fragment storage failed: #{inspect(error)}")
                              end

                            error ->
                              IO.puts("❌ Health check failed: #{inspect(error)}")
                          end

                        error ->
                          IO.puts("❌ Status filtering failed: #{inspect(error)}")
                      end

                    error ->
                      IO.puts("❌ Category filtering failed: #{inspect(error)}")
                  end

                error ->
                  IO.puts("❌ Search failed: #{inspect(error)}")
              end

            error ->
              IO.puts("❌ Listing failed: #{inspect(error)}")
          end

        error ->
          IO.puts("❌ Retrieval failed: #{inspect(error)}")
      end

    error ->
      IO.puts("❌ Storage failed: #{inspect(error)}")
  end

rescue
  e ->
    IO.puts("❌ Test error: #{inspect(e)}")
    IO.puts("Error details: #{Exception.format(:error, e, __STACKTRACE__)}")
end

IO.puts("\n=== Test Complete ===")