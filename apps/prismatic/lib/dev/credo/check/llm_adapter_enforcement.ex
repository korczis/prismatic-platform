if Code.ensure_loaded?(Credo.Check) do
  defmodule Prismatic.LLM.Credo.Check.LLMAdapterEnforcement do
    @moduledoc """
    Credo custom check to enforce LLM calls go through RuntimeAdapter.

    This check prevents direct calls to LLM provider modules (Ollama, OpenAI, Anthropic, etc.)
    outside of the RuntimeAdapter module, ensuring all LLM interactions use the unified adapter pattern.

    ## Why This Matters (P0 Stabilization Requirement)

    Direct LLM provider calls bypass:
    - Centralized logging to Blackboard
    - Session management and tracking
    - Deterministic replay capability
    - UI broadcasting
    - Circuit breaker protection
    - Telemetry emission
    - Error handling consistency

    ## Allowed Patterns

    ✅ `RuntimeAdapter.send_request/1` - Correct usage
    ✅ `RuntimeAdapter.stream_request/1` - Correct usage
    ✅ Calls within `Prismatic.LLM.RuntimeAdapter` module itself
    ✅ Test mocks and test helpers

    ## Forbidden Patterns

    ❌ `Prismatic.LLM.Client.Ollama.chat/2` - Direct provider call
    ❌ `Prismatic.LLM.Client.OpenAI.chat/2` - Direct provider call
    ❌ `Prismatic.LLM.Client.Anthropic.chat/2` - Direct provider call
    ❌ `Prismatic.LLM.chat/3` - Direct facade call (bypasses adapter)

    ## Configuration

    Add to `.credo.exs`:

    ```elixir
    {Prismatic.LLM.Credo.Check.LLMAdapterEnforcement, [
      # Directories to exclude from checks
      exclude_paths: ["test/", "priv/"],

      # Additional allowed modules (e.g., for migration period)
      whitelist_modules: []
    ]}
    ```

    ## Example Violations

    ```elixir
    # ❌ VIOLATION: Direct provider call
    defmodule MyController do
      @spec handle_request() :: term()
      def handle_request do
        Prismatic.LLM.Client.Ollama.chat("Hello", %{}, [])
      end
    end

    # ✅ CORRECT: Use RuntimeAdapter
    defmodule MyController do
      @spec handle_request() :: term()
      def handle_request do
        RuntimeAdapter.send_request(
          provider: :ollama,
          prompt: "Hello",
          session_id: "session_123"
        )
      end
    end
    ```

    ## Exit Status

    This check runs with `mix credo` and will:
    - **Warning**: Print violations to console
    - **Error** (with `--strict`): Exit non-zero, blocking CI/CD pipelines
    """

    use Credo.Check,
      base_priority: :high,
      category: :design,
      param_defaults: [
        exclude_paths: ["test/", "priv/"],
        whitelist_modules: []
      ],
      explanations: [
        check: """
        All LLM provider calls must go through RuntimeAdapter.

        Direct calls to LLM provider modules bypass critical infrastructure:
        - Centralized Blackboard logging for replay
        - Session management and context tracking
        - UI broadcasting for real-time updates
        - Circuit breaker protection
        - Telemetry and monitoring

        Use `RuntimeAdapter.send_request/1` or `RuntimeAdapter.stream_request/1` instead.
        """,
        params: [
          exclude_paths: "List of path patterns to exclude from checking",
          whitelist_modules: "Additional modules allowed to call providers directly"
        ]
      ]

    # Forbidden LLM provider modules
    @provider_modules [
      "Prismatic.LLM.Client.Ollama",
      "Prismatic.LLM.Client.OpenAI",
      "Prismatic.LLM.Client.Anthropic",
      "Prismatic.LLM.Client.LMStudio",
      "Prismatic.LLM.Client.LocalAI",
      # Direct provider client modules
      "Prismatic.LLM.Clients.OpenAI",
      "Prismatic.LLM.Clients.OpenRouter",
      "Prismatic.LLM.Clients.Anthropic",
      "Prismatic.LLM.Clients.Ollama",
      "Prismatic.LLM.Clients.LMStudio"
    ]

    # Forbidden direct facade calls
    @facade_calls [
      "Prismatic.LLM.chat",
      "Prismatic.LLM.chat_with_messages",
      "Prismatic.LLM.stream",
      "Prismatic.LLM.stream_with_messages",
      "Prismatic.LLM.embed"
    ]

    # Additional forbidden functions on provider modules
    @forbidden_functions [:chat, :stream, :embed, :run, :ask, :complete]

    # Modules allowed to call providers directly (internal LLM subsystem)
    @whitelist_modules [
      "Prismatic.LLM.RuntimeAdapter",
      "Prismatic.LLM.RuntimeAdapterTest",
      "Prismatic.LLM.Client.Behaviour",
      # Internal LLM routing module (used by RuntimeAdapter)
      "Prismatic.LLM.Client",
      # RuntimeAdapter implementation modules
      "Prismatic.LLM.RuntimeAdapter.Ollama",
      "Prismatic.LLM.RuntimeAdapter.OpenAI",
      "Prismatic.LLM.RuntimeAdapter.Anthropic"
    ]

    @doc false
    @impl Credo.Check
    @spec run(term(), term()) :: term()
    def run(%SourceFile{} = source_file, params) do
      issue_meta = IssueMeta.for(source_file, params)

      # Get configuration
      exclude_paths = Params.get(params, :exclude_paths, ["test/", "priv/"])
      whitelist_modules = Params.get(params, :whitelist_modules, [])
      all_whitelisted = @whitelist_modules ++ whitelist_modules

      # Skip excluded paths
      if should_skip?(source_file.filename, exclude_paths) do
        []
      else
        # Traverse AST and find violations
        Credo.Code.prewalk(source_file, &traverse(&1, &2, issue_meta, all_whitelisted))
      end
    end

    # Traverse AST nodes
    defp traverse(
           {:defmodule, _, [{:__aliases__, _, module_parts}, _]} = ast,
           issues,
           _issue_meta,
           _whitelist
         ) do
      _module_name = module_parts |> Enum.map(&Atom.to_string/1) |> Enum.join(".")

      # Continue traversing to find violations in this module
      {ast, issues}
    end

    # Detect direct provider module calls (e.g., Ollama.chat(...))
    defp traverse(
           {{:., _, [{:__aliases__, meta, module_parts}, function_name]}, _, _args} = ast,
           issues,
           issue_meta,
           _whitelist
         )
         when is_list(module_parts) and is_atom(function_name) do
      module_name =
        module_parts
        |> Enum.map(fn
          atom when is_atom(atom) -> Atom.to_string(atom)
          # Handle __MODULE__ special form
          {:__MODULE__, _, _} -> "__MODULE__"
          other when is_binary(other) -> other
          # Fallback for any other AST node
          other -> inspect(other)
        end)
        |> Enum.join(".")

      full_call = "#{module_name}.#{function_name}"

      cond do
        # Check if calling forbidden provider module with any forbidden function
        Enum.member?(@provider_modules, module_name) and function_name in @forbidden_functions ->
          issue =
            create_issue(issue_meta, Map.get(meta, :line), module_name, function_name, :provider)

          {ast, [issue | issues]}

        # Check if calling forbidden facade function
        Enum.member?(@facade_calls, full_call) ->
          issue =
            create_issue(issue_meta, Map.get(meta, :line), module_name, function_name, :facade)

          {ast, [issue | issues]}

        true ->
          {ast, issues}
      end
    end

    # Continue traversal for other nodes
    defp traverse(ast, issues, _issue_meta, _whitelist) do
      {ast, issues}
    end

    # Create Credo issue for violation
    defp create_issue(issue_meta, line_no, module, function, violation_type) do
      format_issue(
        issue_meta,
        message: build_message(module, function, violation_type),
        line_no: line_no,
        trigger: "#{module}.#{function}"
      )
    end

    # Build violation message based on type
    defp build_message(module, function, :provider) do
      """
      Direct LLM provider call detected: #{module}.#{function}

      This bypasses RuntimeAdapter infrastructure (logging, replay, circuit breaker).

      ✅ Use instead: RuntimeAdapter.send_request(provider: :#{extract_provider(module)}, prompt: ..., session_id: ...)
      """
    end

    defp build_message(module, function, :facade) do
      """
      Direct LLM facade call detected: #{module}.#{function}

      This bypasses RuntimeAdapter infrastructure (logging, replay, session management).

      ✅ Use instead: RuntimeAdapter.send_request(provider: :ollama, prompt: ..., session_id: ...)
      """
    end

    # Extract provider name from module (e.g., "Prismatic.LLM.Client.Ollama" -> "ollama")
    defp extract_provider(module_name) do
      provider_name =
        module_name
        |> String.split(".")
        |> List.last()
        |> String.downcase()

      # Safe atom conversion with whitelist
      case provider_name do
        name when name in ["openai", "anthropic", "ollama", "groq", "cohere", "huggingface"] ->
          String.to_existing_atom(name)

        _ ->
          # For unknown providers, use a safe default or return string
          :unknown_provider
      end
    end

    # Check if file path should be skipped
    defp should_skip?(filename, exclude_paths) do
      Enum.any?(exclude_paths, fn path ->
        String.contains?(filename, path)
      end)
    end
  end
end
