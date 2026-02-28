# LLM Hub Seed Data
# Run with: mix run apps/prismatic_web/priv/repo/seeds_llm.exs --repo PrismaticWeb.Repo

alias PrismaticWeb.Repo
alias PrismaticWeb.Schemas.LlmAgents
alias PrismaticWeb.Schemas.LlmSocieties

# Create a default society
{:ok, society} =
  %LlmSocieties{}
  |> LlmSocieties.changeset(%{
    name: "Default Society",
    description: "Default society for LLM agents",
    tags: ["default", "general"],
    settings: %{}
  })
  |> Repo.insert()

IO.puts("Created society: #{society.name}")

# Create OpenAI GPT-4 agent
{:ok, gpt4_agent} =
  %LlmAgents{}
  |> LlmAgents.changeset(%{
    society_id: society.id,
    name: "GPT-4 Assistant",
    role: "General purpose AI assistant",
    provider: "openai",
    model: "gpt-4",
    system_prompt: "You are a helpful AI assistant. Provide accurate and helpful responses.",
    params: %{
      "temperature" => 0.7,
      "max_tokens" => 2000
    },
    memory_policy: "short",
    tags: ["openai", "gpt-4", "assistant"]
  })
  |> Repo.insert()

IO.puts("Created agent: #{gpt4_agent.name}")

# Create Claude agent
{:ok, claude_agent} =
  %LlmAgents{}
  |> LlmAgents.changeset(%{
    society_id: society.id,
    name: "Claude Assistant",
    role: "Thoughtful AI assistant",
    provider: "anthropic",
    model: "claude-3-sonnet-20240229",
    system_prompt: "You are Claude, an AI assistant created by Anthropic. Be helpful, harmless, and honest.",
    params: %{
      "max_tokens" => 2000
    },
    memory_policy: "short",
    tags: ["anthropic", "claude", "assistant"]
  })
  |> Repo.insert()

IO.puts("Created agent: #{claude_agent.name}")

# Create Ollama agent (for local testing)
{:ok, ollama_agent} =
  %LlmAgents{}
  |> LlmAgents.changeset(%{
    society_id: society.id,
    name: "Llama 3.1 Local",
    role: "Local AI assistant",
    provider: "ollama",
    model: "llama3.1:8b",
    system_prompt: "You are a helpful AI assistant running locally. Provide clear and concise responses.",
    params: %{
      "temperature" => 0.7
    },
    memory_policy: "short",
    tags: ["ollama", "llama", "local"]
  })
  |> Repo.insert()

IO.puts("Created agent: #{ollama_agent.name}")

# Create LM Studio agent
{:ok, lmstudio_agent} =
  %LlmAgents{}
  |> LlmAgents.changeset(%{
    society_id: society.id,
    name: "LM Studio Local",
    role: "Local development assistant",
    provider: "lmstudio",
    model: "local-model",
    system_prompt: "You are a development-focused AI assistant. Help with coding and technical questions.",
    params: %{
      "temperature" => 0.5,
      "max_tokens" => 1500
    },
    memory_policy: "short",
    tags: ["lmstudio", "local", "development"]
  })
  |> Repo.insert()

IO.puts("Created agent: #{lmstudio_agent.name}")

IO.puts("\nSeed data created successfully!")
IO.puts("Society: #{society.id}")
IO.puts("Agents: #{length([gpt4_agent, claude_agent, ollama_agent, lmstudio_agent])}")
