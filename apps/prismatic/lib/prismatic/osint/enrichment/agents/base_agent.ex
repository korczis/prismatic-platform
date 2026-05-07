defmodule Prismatic.OSINT.Enrichment.Agents.BaseAgent do
  @moduledoc """
  Base behavior for all enrichment agents.

  All agents must implement the `process/1` callback.
  """

  @callback process(map()) :: {:ok, map()} | {:error, term()}

  defmacro __using__(_opts) do
    quote do
      @behaviour Prismatic.OSINT.Enrichment.Agents.BaseAgent

      alias Prismatic.OSINT.Enrichment.{ClaudeClient, PromptBuilder}
      require Logger

      @doc """
      Processes the enrichment task with the given context.
      """
      @impl true
      @spec process(term()) :: term()
      def process(context) do
        agent_name = __MODULE__ |> Module.split() |> List.last()
        Logger.info("#{agent_name} processing: #{Map.get(context, :file_path, "unknown")}")

        with {:ok, prompt} <- build_prompt(context),
             {:ok, response} <- call_claude(prompt, context),
             {:ok, parsed} <- parse_response(response) do
          {:ok, parsed}
        else
          {:error, reason} ->
            Logger.error("#{agent_name} failed: #{inspect(reason)}")
            {:error, reason}
        end
      end

      @doc """
      Builds the prompt for this agent.
      Override in child modules to customize.
      """
      @spec build_prompt(term()) :: term()
      def build_prompt(context) do
        template_name = get_template_name()
        PromptBuilder.render(template_name, context)
      end

      @doc """
      Calls Claude API with appropriate configuration.
      Override to customize model settings.
      """
      @spec call_claude(term(), term()) :: term()
      def call_claude(prompt, _context) do
        config = get_agent_config()

        ClaudeClient.chat(prompt,
          model: Map.get(config, :model),
          max_tokens: Map.get(config, :max_tokens),
          temperature: Map.get(config, :temperature)
        )
      end

      @doc """
      Parses the response from Claude.
      Override in child modules for custom parsing.
      """
      @spec parse_response(term()) :: term()
      def parse_response(%{content: content}) do
        ClaudeClient.parse_json_response(content)
      end

      @doc """
      Gets the template name for this agent.
      Override in child modules.
      """
      @spec get_template_name() :: {:ok, term()} | {:error, term()}
      def get_template_name do
        agent_name =
          __MODULE__
          |> Module.split()
          |> List.last()
          |> Macro.underscore()

        "agents/#{agent_name}.md.eex"
      end

      @doc """
      Gets the configuration for this agent.
      Override to customize.
      """
      @spec get_agent_config() :: {:ok, term()} | {:error, term()}
      def get_agent_config do
        agent_name =
          __MODULE__
          |> Module.split()
          |> List.last()
          |> Macro.underscore()

        # Keep agent name as string to avoid atom creation
        # Config keys should be strings in Application config
        Application.get_env(:prismatic, :enrichment_agent_configs, %{})
        |> Map.get(agent_name, default_config())
      end

      defp default_config do
        %{
          model: "claude-sonnet-4-20250514",
          max_tokens: 8000,
          temperature: 0.5
        }
      end

      # Allow overriding
      defoverridable build_prompt: 1,
                     call_claude: 2,
                     parse_response: 1,
                     get_template_name: 0,
                     get_agent_config: 0
    end
  end
end
