defmodule PrismaticWeb.SdkLive do
  @moduledoc """
  Prismatic SDK v0.8.0 showcase page.

  Demonstrates the complete SDK package with type-safe client libraries for:
  - TypeScript (Node.js/Browser)
  - Python (3.8+)
  - Elixir (OTP 24+)
  - Go (1.19+)

  Features:
  - Auto-generated API clients from OpenAPI spec
  - Complete type definitions and documentation
  - Authentication handling (Bearer tokens, API keys)
  - Error handling with retries and circuit breakers
  - Real-time WebSocket support for LiveView integration
  """
  use PrismaticWeb, :live_view

  # SDK module will be implemented as part of the OSS package ecosystem

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Prismatic SDK v0.8.0")
      |> assign(:sdk_languages, build_sdk_languages())
      |> assign(:code_examples, build_code_examples())
      |> assign(:selected_language, "typescript")
      |> assign(:installation_commands, build_installation_commands())
      |> assign(:feature_matrix, build_feature_matrix())
      |> assign(:api_endpoints, build_api_endpoints())

    {:ok, socket}
  end

  @impl true
  def handle_event("select_language", %{"language" => language}, socket) do
    {:noreply, assign(socket, :selected_language, language)}
  end

  @impl true
  def handle_event("copy_code", %{"code" => _code}, socket) do
    {:noreply, put_flash(socket, :info, "Code copied to clipboard!")}
  end

  @impl true
  def handle_event("download_sdk", %{"language" => language}, socket) do
    case language do
      "typescript" ->
        {:noreply, redirect(socket, external: "https://www.npmjs.com/package/@prismatic/sdk")}

      "python" ->
        {:noreply, redirect(socket, external: "https://pypi.org/project/prismatic-sdk/")}

      "elixir" ->
        {:noreply, redirect(socket, external: "https://hex.pm/packages/prismatic_sdk")}

      "go" ->
        {:noreply, redirect(socket, external: "https://pkg.go.dev/github.com/prismatic/go-sdk")}

      _ ->
        {:noreply, put_flash(socket, :info, "SDK download coming soon!")}
    end
  end

  @impl true
  def handle_event("try_playground", _params, socket) do
    {:noreply, redirect(socket, to: "/sdk/playground")}
  end

  # Private functions

  defp build_sdk_languages do
    [
      %{
        id: "typescript",
        name: "TypeScript",
        icon: "hero-code-bracket",
        description: "Full-featured client with TypeScript definitions",
        package: "@prismatic/sdk",
        version: "0.8.0",
        size: "125KB",
        color: "blue"
      },
      %{
        id: "python",
        name: "Python",
        icon: "hero-command-line",
        description: "Pythonic async/await API with type hints",
        package: "prismatic-sdk",
        version: "0.8.0",
        size: "89KB",
        color: "green"
      },
      %{
        id: "elixir",
        name: "Elixir",
        icon: "hero-bolt",
        description: "OTP-compliant GenServer-based client",
        package: "prismatic_sdk",
        version: "0.8.0",
        size: "156KB",
        color: "purple"
      },
      %{
        id: "go",
        name: "Go",
        icon: "hero-cog-6-tooth",
        description: "Concurrent client with context support",
        package: "github.com/prismatic/go-sdk",
        version: "v0.8.0",
        size: "78KB",
        color: "amber"
      }
    ]
  end

  defp build_code_examples do
    %{
      "typescript" => %{
        installation: "npm install @prismatic/sdk",
        usage: """
        import { PrismaticClient } from '@prismatic/sdk';

        const client = new PrismaticClient({
          apiKey: process.env.PRISMATIC_API_KEY,
          endpoint: 'https://api.prismatic.dev'
        });

        // Query intelligence data
        const result = await client.intelligence.search({
          query: 'domain:example.com',
          sources: ['osint', 'financial'],
          limit: 100
        });

        // Real-time updates via WebSocket
        client.subscribe('intelligence:updates', (data) => {
          console.log('New intelligence data:', data);
        });
        """,
        types: """
        interface IntelligenceQuery {
          query: string;
          sources?: string[];
          limit?: number;
          filters?: Record<string, any>;
        }

        interface IntelligenceResult {
          id: string;
          source: string;
          data: Record<string, any>;
          confidence: number;
          timestamp: string;
        }
        """
      },
      "python" => %{
        installation: "pip install prismatic-sdk",
        usage: """
        from prismatic_sdk import PrismaticClient
        import asyncio

        async def main():
            client = PrismaticClient(
                api_key=os.getenv('PRISMATIC_API_KEY'),
                endpoint='https://api.prismatic.dev'
            )

            # Query intelligence data
            result = await client.intelligence.search(
                query='domain:example.com',
                sources=['osint', 'financial'],
                limit=100
            )

            # Async iteration over results
            async for item in client.intelligence.stream(query):
                print(f'New data: {item}')

        asyncio.run(main())
        """,
        types: """
        from typing import List, Dict, Any, Optional
        from dataclasses import dataclass

        @dataclass
        class IntelligenceQuery:
            query: str
            sources: Optional[List[str]] = None
            limit: Optional[int] = None
            filters: Optional[Dict[str, Any]] = None

        @dataclass
        class IntelligenceResult:
            id: str
            source: str
            data: Dict[str, Any]
            confidence: float
            timestamp: str
        """
      },
      "elixir" => %{
        installation: "# mix.exs\n{:prismatic_sdk, \"~> 0.8\"}",
        usage: """
        # Start the SDK client
        {:ok, pid} = PrismaticSDK.start_link([
          api_key: System.get_env("PRISMATIC_API_KEY"),
          endpoint: "https://api.prismatic.dev"
        ])

        # Query intelligence data
        {:ok, results} = PrismaticSDK.Intelligence.search(pid, %{
          query: "domain:example.com",
          sources: ["osint", "financial"],
          limit: 100
        })

        # Subscribe to real-time updates
        PrismaticSDK.subscribe(pid, "intelligence:updates")

        # Handle messages in your GenServer
        def handle_info({:prismatic_update, data}, state) do
          Logger.info("New intelligence data: \#{inspect(data)}")
          {:noreply, state}
        end
        """,
        types: """
        @type intelligence_query :: %{
          query: String.t(),
          sources: [String.t()] | nil,
          limit: pos_integer() | nil,
          filters: map() | nil
        }

        @type intelligence_result :: %{
          id: String.t(),
          source: String.t(),
          data: map(),
          confidence: float(),
          timestamp: String.t()
        }
        """
      },
      "go" => %{
        installation: "go get github.com/prismatic/go-sdk@v0.8.0",
        usage: """
        package main

        import (
            "context"
          IO.puts(
            "github.com/prismatic/go-sdk"
        )

        func main() {
            client := prismatic.NewClient(&prismatic.Config{
                APIKey:   os.Getenv("PRISMATIC_API_KEY"),
                Endpoint: "https://api.prismatic.dev",
            })

            ctx := context.Background()

            // Query intelligence data
            results, err := client.Intelligence.Search(ctx, &prismatic.IntelligenceQuery{
                Query:   "domain:example.com",
                Sources: []string{"osint", "financial"},
                Limit:   100,
            })

            // Stream real-time updates
            updates, err := client.Intelligence.Stream(ctx, query)
            for update := range updates {
                fmt.Printf("New data: %+v\\n", update)
            }
        }
        """,
        types: """
        type IntelligenceQuery struct {
            Query   string            `json:"query"`
            Sources []string          `json:"sources,omitempty"`
            Limit   int               `json:"limit,omitempty"`
            Filters map[string]any    `json:"filters,omitempty"`
        }

        type IntelligenceResult struct {
            ID         string         `json:"id"`
            Source     string         `json:"source"`
            Data       map[string]any `json:"data"`
            Confidence float64        `json:"confidence"`
            Timestamp  string         `json:"timestamp"`
        }
        """
      }
    }
  end

  defp build_installation_commands do
    %{
      "typescript" => "npm install @prismatic/sdk",
      "python" => "pip install prismatic-sdk",
      "elixir" => "# Add to mix.exs\n{:prismatic_sdk, \"~> 0.8\"}",
      "go" => "go get github.com/prismatic/go-sdk@v0.8.0"
    }
  end

  defp build_feature_matrix do
    [
      %{feature: "Type Safety", typescript: true, python: true, elixir: true, go: true},
      %{feature: "Async Support", typescript: true, python: true, elixir: true, go: true},
      %{feature: "WebSocket Streaming", typescript: true, python: true, elixir: true, go: true},
      %{feature: "Authentication", typescript: true, python: true, elixir: true, go: true},
      %{feature: "Error Handling", typescript: true, python: true, elixir: true, go: true},
      %{feature: "Circuit Breaker", typescript: true, python: true, elixir: true, go: true},
      %{feature: "Retry Logic", typescript: true, python: true, elixir: true, go: true},
      %{feature: "Rate Limiting", typescript: true, python: false, elixir: true, go: true},
      %{feature: "Metrics", typescript: false, python: false, elixir: true, go: true}
    ]
  end

  defp build_api_endpoints do
    [
      %{
        category: "Intelligence",
        endpoints: [
          %{method: "GET", path: "/api/v1/intelligence/search", description: "Search intelligence data"},
          %{method: "POST", path: "/api/v1/intelligence/analyze", description: "Analyze target entity"},
          %{method: "GET", path: "/api/v1/intelligence/sources", description: "List available sources"}
        ]
      },
      %{
        category: "Storage",
        endpoints: [
          %{method: "GET", path: "/api/v1/storage/:adapter/keys", description: "List keys in adapter"},
          %{method: "GET", path: "/api/v1/storage/:adapter/:key", description: "Get value by key"},
          %{method: "PUT", path: "/api/v1/storage/:adapter/:key", description: "Store key-value pair"},
          %{method: "DELETE", path: "/api/v1/storage/:adapter/:key", description: "Delete key"}
        ]
      },
      %{
        category: "Agents",
        endpoints: [
          %{method: "GET", path: "/api/v1/agents", description: "List active agents"},
          %{method: "POST", path: "/api/v1/agents/:id/execute", description: "Execute agent command"},
          %{method: "GET", path: "/api/v1/agents/:id/status", description: "Get agent status"}
        ]
      }
    ]
  end
end
