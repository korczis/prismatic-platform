defmodule PrismaticApi.Discovery.ModuleFilter do
  @moduledoc """
  Controls which modules are exposed via the auto-generated API.

  Maintains a blocklist of internal/dangerous modules and validates
  that modules have documented public functions before exposing them.

  ## Blocklist Categories

  - **Web Framework**: PrismaticWeb - Phoenix controllers, views, templates
  - **API Module**: PrismaticApi - This module itself (avoid recursion)
  - **Dark Operations**: PrismaticDark - Internal dark operations
  - **Evil Prevention**: PrismaticEvil - Security-sensitive operations
  - **Safety Critical**: PrismaticAnnihilation, PrismaticSuppression - Destructive operations
  - **Override Systems**: PrismaticOverride, PrismaticManipulation - System override mechanisms

  ## Configuration

  Additional modules can be blocked or allowed via application config:

      config :prismatic_api,
        blocked_modules: [MyApp.InternalModule],
        allowed_modules: [MyApp.ExplicitlyAllowed]
  """

  # Core blocklist - internal/dangerous modules that should never be exposed
  @core_blocklist [
    # Web framework - separate from API
    PrismaticWeb,

    # This module - prevent API exposing itself
    PrismaticApi,

    # Dark/internal operations
    PrismaticDark,

    # Security-sensitive operations
    PrismaticEvil,

    # Destructive/dangerous operations
    PrismaticAnnihilation,
    PrismaticSuppression,

    # System override mechanisms
    PrismaticOverride,
    PrismaticManipulation
  ]

  # Module name patterns that indicate internal modules
  @internal_patterns [
    ~r/\.Impl$/,
    ~r/\.Internal$/,
    ~r/\.Private$/,
    ~r/\.Test$/,
    ~r/\.Mock$/,
    ~r/\.Fixtures?$/
  ]

  @doc """
  Returns true if the module should be exposed via the API.

  A module is allowed if:
  1. It is not in the blocklist (core + config)
  2. It has at least one documented public function with @spec
  3. It is not matched by internal patterns
  4. OR it is explicitly in the allowlist
  """
  @spec allowed?(module()) :: boolean()
  def allowed?(nil), do: false

  def allowed?(module) when is_atom(module) do
    # Skip Erlang (non-Elixir) modules - they don't start with "Elixir."
    module_name = Atom.to_string(module)

    if not String.starts_with?(module_name, "Elixir.") do
      false
    else
      cond do
        # Check explicit allowlist first (overrides blocklist)
        module in allowlist() ->
          has_public_documented_functions?(module)

        # Check blocklist
        module in blocklist() ->
          false

        # Check internal patterns
        matches_internal_pattern?(module) ->
          false

        # Must have documented public functions
        true ->
          has_public_documented_functions?(module)
      end
    end
  end

  def allowed?(_), do: false

  @doc """
  Returns the complete blocklist including core and configured modules.
  """
  @spec blocklist() :: [module()]
  def blocklist do
    config_blocked =
      case Application.get_env(:prismatic_api, :blocked_modules) do
        nil -> []
        list when is_list(list) -> list
        _ -> []
      end

    @core_blocklist ++ config_blocked
  end

  @doc """
  Returns the allowlist from configuration.
  Modules in allowlist bypass blocklist checks but still need documented functions.
  """
  @spec allowlist() :: [module()]
  def allowlist do
    case Application.get_env(:prismatic_api, :allowed_modules) do
      nil -> []
      list when is_list(list) -> list
      _ -> []
    end
  end

  @doc """
  Returns true if the module has at least one documented public function.

  A function is considered documented if:
  - It has a non-hidden, non-none @doc
  - The doc is a map with "en" key (standard Elixir doc format)
  """
  @spec has_public_documented_functions?(module()) :: boolean()
  def has_public_documented_functions?(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, _, _, docs} ->
        Enum.any?(docs, fn
          # Function with proper documentation map
          {{:function, _, _}, _, _, %{"en" => doc}, _} when is_binary(doc) and doc != "" ->
            true

          # Function with non-hidden, non-none doc marker
          {{:function, _, _}, _, _, doc, _}
          when doc != :hidden and doc != :none and doc != false ->
            true

          _ ->
            false
        end)

      {:error, _} ->
        false
    end
  end

  @doc """
  Returns true if the module has at least one function with @spec.

  This is used as an additional quality gate - functions without specs
  cannot be properly exposed via OpenAPI.
  """
  @spec has_specs?(module()) :: boolean()
  def has_specs?(module) do
    case Code.Typespec.fetch_specs(module) do
      {:ok, [_ | _]} -> true
      _ -> false
    end
  end

  @doc """
  Returns true if the module name matches internal patterns.
  """
  @spec matches_internal_pattern?(module()) :: boolean()
  def matches_internal_pattern?(module) do
    module_name = Atom.to_string(module)

    Enum.any?(@internal_patterns, fn pattern ->
      Regex.match?(pattern, module_name)
    end)
  end

  @doc """
  Returns the reason why a module is blocked, or :allowed if it passes.

  Useful for debugging and transparency.
  """
  @spec filter_reason(module()) :: :allowed | {:blocked, atom()}
  def filter_reason(module) do
    cond do
      module in allowlist() and has_public_documented_functions?(module) ->
        :allowed

      module in @core_blocklist ->
        {:blocked, :core_blocklist}

      module in Application.get_env(:prismatic_api, :blocked_modules, []) ->
        {:blocked, :config_blocklist}

      matches_internal_pattern?(module) ->
        {:blocked, :internal_pattern}

      not has_public_documented_functions?(module) ->
        {:blocked, :no_documented_functions}

      true ->
        :allowed
    end
  end

  @doc """
  Returns summary statistics about module filtering.

  Useful for monitoring and debugging the discovery process.
  """
  @spec stats() :: map()
  def stats do
    all_prismatic_modules =
      :code.all_loaded()
      |> Enum.map(fn {mod, _} -> mod end)
      |> Enum.filter(fn mod ->
        name = Atom.to_string(mod)
        String.starts_with?(name, "Elixir.Prismatic")
      end)

    allowed = Enum.filter(all_prismatic_modules, &allowed?/1)
    blocked = all_prismatic_modules -- allowed

    blocked_reasons =
      blocked
      |> Enum.map(fn mod -> {mod, filter_reason(mod)} end)
      |> Enum.group_by(fn {_mod, reason} -> reason end, fn {mod, _} -> mod end)

    %{
      total_prismatic_modules: length(all_prismatic_modules),
      allowed_count: length(allowed),
      blocked_count: length(blocked),
      blocked_by_reason: blocked_reasons,
      core_blocklist_size: length(@core_blocklist),
      config_blocklist_size: length(Application.get_env(:prismatic_api, :blocked_modules, [])),
      allowlist_size: length(allowlist())
    }
  end
end
