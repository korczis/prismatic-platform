defmodule Mix.Tasks.Prompt.Run do
  @moduledoc """
  Execute a prompt from the prompt library.

  ## Usage

      # Run prompt with parameters
      mix prompt.run "osint-intelligence-development" --param target=company.com --param depth=3

      # Specify provider and model
      mix prompt.run "analysis-prompt" --provider openai --model gpt-4 --param data="..."

      # Output formats
      mix prompt.run "prompt-name" --output json
      mix prompt.run "prompt-name" --output markdown
      mix prompt.run "prompt-name" --output text

      # List available prompts
      mix prompt.run --list

      # Show prompt metadata
      mix prompt.run "prompt-name" --info

  ## Parameters

  Parameters are passed via `--param key=value` flags. Multiple parameters
  can be specified.

  ## Output Formats

  - `text` - Plain text output (default)
  - `json` - JSON formatted result
  - `markdown` - Markdown formatted output

  ## Examples

      # OSINT investigation
      mix prompt.run "osint-intelligence-development" \\
        --param target="company.com" \\
        --param depth=3 \\
        --param include_social=true

      # Storage adapter development
      mix prompt.run "storage-adapter-development" \\
        --param adapter_name="S3Adapter" \\
        --param backend="AWS S3" \\
        --provider anthropic \\
        --model claude-3-5-sonnet-20241022

      # Analysis with JSON output
      mix prompt.run "data-analysis" \\
        --param data="..." \\
        --output json
  """

  use Mix.Task
  require Logger

  alias Prismatic.PromptEngine

  @switches [
    param: :keep,
    provider: :string,
    model: :string,
    temperature: :float,
    max_tokens: :integer,
    output: :string,
    list: :boolean,
    info: :boolean,
    cache: :boolean,
    timeout: :integer
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Start application
    Mix.Task.run("app.start")

    {opts, args, _invalid} = OptionParser.parse(args, switches: @switches)

    cond do
      Map.get(opts, :list) ->
        list_prompts()

      Map.get(opts, :info) && length(args) > 0 ->
        show_info(hd(args))

      length(args) > 0 ->
        execute_prompt(hd(args), opts)

      true ->
        Mix.shell().error("Usage: mix prompt.run <prompt-name> [options]")
        Mix.shell().info("Run 'mix prompt.run --list' to see available prompts")
        exit({:shutdown, 1})
    end
  end

  defp list_prompts do
    Mix.shell().info("\n📚 Available Prompts\n")

    # PromptEngine.list_prompts/0 always returns {:ok, prompts}
    {:ok, prompts} = PromptEngine.list_prompts()

    if prompts == [] do
      Mix.shell().info("No prompts found in .claude/prompts/")
    else
      prompts
      |> Enum.group_by(& &1.category)
      |> Enum.each(fn {category, category_prompts} ->
        Mix.shell().info("\n#{category || "general"} (#{length(category_prompts)})")
        Mix.shell().info(String.duplicate("-", 60))

        Enum.each(category_prompts, fn prompt ->
          Mix.shell().info("  • #{prompt.name}")

          if prompt.description do
            Mix.shell().info("    #{prompt.description}")
          end

          if prompt.required_params != [] do
            params = Enum.join(prompt.required_params, ", ")
            Mix.shell().info("    Required params: #{params}")
          end
        end)
      end)

      Mix.shell().info("\n")
    end
  end

  defp show_info(prompt_name) do
    # PromptEngine.get_metadata/1 always returns {:ok, metadata}
    # Note: Currently returns empty map - full implementation pending
    {:ok, metadata} = PromptEngine.get_metadata(prompt_name)

    if map_size(metadata) == 0 do
      Mix.shell().info("\n📄 Prompt: #{prompt_name}")
      Mix.shell().info("Note: Prompt metadata not yet implemented")
      Mix.shell().info("Run 'mix prompt.run --list' to see available prompts\n")
    else
      Mix.shell().info("\n📄 Prompt: #{Map.get(metadata, :name, prompt_name)}\n")
      Mix.shell().info("Category: #{Map.get(metadata, :category, "general")}")

      if description = Map.get(metadata, :description) do
        Mix.shell().info("Description: #{description}")
      end

      if file_path = Map.get(metadata, :file_path) do
        Mix.shell().info("File: #{file_path}")
      end

      case Map.get(metadata, :required_params, []) do
        [] ->
          :ok

        required_params ->
          Mix.shell().info("\nRequired Parameters:")
          Enum.each(required_params, fn param -> Mix.shell().info("  • #{param}") end)
      end

      case Map.get(metadata, :optional_params, []) do
        [] ->
          :ok

        optional_params ->
          Mix.shell().info("\nOptional Parameters:")
          Enum.each(optional_params, fn param -> Mix.shell().info("  • #{param}") end)
      end

      case Map.get(metadata, :tags, []) do
        [] -> :ok
        tags -> Mix.shell().info("\nTags: #{Enum.join(tags, ", ")}")
      end

      if loaded_at = Map.get(metadata, :loaded_at) do
        Mix.shell().info("\nLoaded: #{Calendar.strftime(loaded_at, "%Y-%m-%d %H:%M:%S")}")
      end

      Mix.shell().info("\n")
    end
  end

  defp execute_prompt(prompt_name, opts) do
    Mix.shell().info("\n🚀 Executing prompt: #{prompt_name}\n")

    # Parse parameters
    params = parse_params(Map.get(opts, :param, []))

    # Build execution options
    exec_opts =
      []
      |> maybe_add_opt(:provider, Map.get(opts, :provider))
      |> maybe_add_opt(:model, Map.get(opts, :model))
      |> maybe_add_opt(:temperature, Map.get(opts, :temperature))
      |> maybe_add_opt(:max_tokens, Map.get(opts, :max_tokens))
      |> maybe_add_opt(:timeout, Map.get(opts, :timeout))
      |> maybe_add_opt(:cache, Map.get(opts, :cache))

    # Execute prompt
    start_time = System.monotonic_time(:millisecond)

    case PromptEngine.run(prompt_name, params, exec_opts) do
      {:ok, result} ->
        end_time = System.monotonic_time(:millisecond)
        execution_time = end_time - start_time

        # Output result
        output_format = Map.get(opts, :output) || "text"
        output_result(result, output_format)

        # Show metadata
        Mix.shell().info("\n" <> String.duplicate("-", 60))
        Mix.shell().info("Provider: #{result.metadata.provider}")
        Mix.shell().info("Model: #{result.metadata.model}")

        Mix.shell().info(
          "Tokens: #{result.metadata.tokens.total} (prompt: #{result.metadata.tokens.prompt}, completion: #{result.metadata.tokens.completion})"
        )

        Mix.shell().info("Execution time: #{execution_time}ms")
        Mix.shell().info("Timestamp: #{Calendar.strftime(result.timestamp, "%Y-%m-%d %H:%M:%S")}")
        Mix.shell().info("")

      {:error, {:prompt_not_found, _}} ->
        Mix.shell().error("Prompt not found: #{prompt_name}")
        Mix.shell().info("Run 'mix prompt.run --list' to see available prompts")
        exit({:shutdown, 1})

      {:error, {:missing_variable, var}} ->
        Mix.shell().error("Missing required parameter: #{var}")
        Mix.shell().info("\nUse --param #{var}=<value> to provide the parameter")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Execution failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  # Memory Safety: Valid parameter keys for prompt execution
  @valid_param_keys ~w(
    model temperature max_tokens top_p presence_penalty frequency_penalty
    input output format verbose debug stream cache provider
    context system_prompt user_prompt assistant_prompt
    name description tags category priority
  )a

  defp parse_params(param_list) do
    import PrismaticCore.SafeAtoms

    param_list
    |> Enum.reduce(%{}, fn param_str, acc ->
      case String.split(param_str, "=", parts: 2) do
        [key, value] ->
          # Try to parse value as appropriate type
          parsed_value = parse_value(value)
          # CASCADE: Use safe_config_atom for parameter keys
          safe_key = safe_param_key(key)
          Map.put(acc, safe_key, parsed_value)

        _ ->
          Mix.shell().error("Invalid parameter format: #{param_str}")
          Mix.shell().info("Use: --param key=value")
          exit({:shutdown, 1})
      end
    end)
  end

  # CASCADE: Safe parameter key conversion using whitelist validation
  defp safe_param_key(key) when is_binary(key) do
    import PrismaticCore.SafeAtoms

    # Try whitelist first
    case safe_config_atom(key, @valid_param_keys) do
      {:ok, atom} ->
        atom

      {:error, _} ->
        # For unknown keys, validate format before creating atom
        if String.length(key) <= 64 and Regex.match?(~r/^[a-z][a-z0-9_]*$/, key) do
          # Memory-safe: validated CLI parameter key (regex [a-z][a-z0-9_]* + 64 char max length)
          # Using String.to_atom is safe here due to strict validation and bounded input
          String.to_atom(key)
        else
          Mix.shell().error("Invalid parameter key: #{key}")
          exit({:shutdown, 1})
        end
    end
  end

  defp parse_value(value) do
    cond do
      value in ["true", "false"] ->
        value == "true"

      Regex.match?(~r/^\d+$/, value) ->
        String.to_integer(value)

      Regex.match?(~r/^\d+\.\d+$/, value) ->
        String.to_float(value)

      true ->
        value
    end
  end

  defp maybe_add_opt(opts, _key, nil), do: opts

  defp maybe_add_opt(opts, key, value) do
    Keyword.put(opts, key, parse_opt_value(key, value))
  end

  # Memory Safety: Whitelist of valid LLM providers
  defp parse_opt_value(:provider, value) do
    case String.downcase(value) do
      "openai" ->
        :openai

      "anthropic" ->
        :anthropic

      "ollama" ->
        :ollama

      "lm_studio" ->
        :lm_studio

      "lmstudio" ->
        :lm_studio

      "mock" ->
        :mock

      "local" ->
        :local

      "azure" ->
        :azure

      "google" ->
        :google

      "bedrock" ->
        :bedrock

      other ->
        Mix.shell().error(
          "Unknown provider: #{other}. Valid: openai, anthropic, ollama, lm_studio, azure, google, bedrock"
        )

        :openai
    end
  end

  defp parse_opt_value(:cache, "false"), do: false
  defp parse_opt_value(:cache, _), do: true
  defp parse_opt_value(_key, value), do: value

  defp output_result(result, "json") do
    json =
      Jason.encode!(
        %{
          content: result.content,
          metadata: result.metadata,
          timestamp: DateTime.to_iso8601(result.timestamp),
          execution_time_ms: result.execution_time_ms
        },
        pretty: true
      )

    Mix.shell().info(json)
  end

  defp output_result(result, "markdown") do
    Mix.shell().info("# Prompt Result\n")
    Mix.shell().info(result.content)
  end

  defp output_result(result, _text) do
    Mix.shell().info(result.content)
  end
end
