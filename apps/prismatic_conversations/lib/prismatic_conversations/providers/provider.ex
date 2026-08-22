defmodule PrismaticConversations.Providers.Provider do
  @moduledoc """
  Behaviour and self-registration macro for conversation import providers.

  Mirrors `PrismaticOsintCore.Tool`'s pattern (`use` + `register_*` macro +
  `@after_compile` compile-time registration into an ETS-backed registry)
  rather than inventing a new adapter mechanism. A provider module declares
  its identity/capabilities once and the registry discovers it automatically
  at boot — no hand-maintained provider list anywhere in the codebase.

  ## Usage

      defmodule PrismaticConversations.Providers.ChatgptExport.Provider do
        use PrismaticConversations.Providers.Provider

        register_provider(%{
          provider_id: "chatgpt_export",
          provider: "openai",
          provider_variant: "chatgpt_export",
          status: :production,
          capabilities: %{
            bulk_import: true,
            incremental_import: :snapshot_diff,
            live_sync: false,
            attachments: :where_available,
            conversation_branches: :detect,
            tool_calls: true,
            timestamps: true,
            model_metadata: true,
            deletion_state: :unknown
          }
        })

        # detect/1, inspect_input/1, import/2, normalize/2 implementations...
      end

  Every capability is a *claimed* fact about this provider only — the
  mission's own doctrine (§0.1, §38) forbids claiming `bulk_import: true`
  or similar until it is actually implemented and evidenced; `status:
  :scaffold` providers should declare only the capabilities they truly have.
  """

  @type capability_value :: boolean() | :detect | :snapshot_diff | :where_available | :unknown | atom()

  @type capabilities :: %{
          optional(:bulk_import) => boolean(),
          optional(:incremental_import) => capability_value(),
          optional(:live_sync) => boolean(),
          optional(:attachments) => capability_value(),
          optional(:conversation_branches) => capability_value(),
          optional(:tool_calls) => boolean(),
          optional(:timestamps) => boolean(),
          optional(:model_metadata) => boolean(),
          optional(:deletion_state) => capability_value(),
          optional(:projects) => boolean(),
          optional(:workspace_metadata) => boolean()
        }

  @type status :: :production | :scaffold | :research | :import_only

  @type provider_config :: %{
          provider_id: String.t(),
          provider: String.t(),
          provider_variant: String.t(),
          status: status(),
          capabilities: capabilities()
        }

  @type detection_result :: {:ok, map()} | {:no_match, term()} | {:error, term()}

  @doc "Machine-stable identity used for CLI `--provider` selection and registry lookup."
  @callback provider_id() :: String.t()

  @doc "Declared capabilities — see `t:capabilities/0`. Must be evidence-backed, not aspirational."
  @callback capabilities() :: capabilities()

  @doc """
  Inspects an input (file path, directory, etc.) and reports whether this
  provider recognizes it, without importing anything. Used by `--dry-run`
  and by generic input auto-detection across all registered providers.
  """
  @callback detect(input :: term()) :: detection_result()

  @optional_callbacks detect: 1

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticConversations.Providers.Provider

      import PrismaticConversations.Providers.Provider, only: [register_provider: 1]
    end
  end

  @doc """
  Registers a provider's static configuration at compile time.
  """
  defmacro register_provider(config) do
    quote do
      Module.register_attribute(__MODULE__, :provider_config, persist: true)
      @provider_config unquote(config)

      PrismaticConversations.Providers.Provider.__validate_config__!(@provider_config)

      @impl PrismaticConversations.Providers.Provider
      def provider_id, do: @provider_config.provider_id

      @impl PrismaticConversations.Providers.Provider
      def capabilities, do: Map.get(@provider_config, :capabilities, %{})

      def get_provider_config, do: @provider_config

      @after_compile PrismaticConversations.Providers.Provider
    end
  end

  @doc false
  def __after_compile__(_env, bytecode) do
    case :beam_lib.chunks(bytecode, [:attributes]) do
      {:ok, {module, [{:attributes, attributes}]}} ->
        case Keyword.get(attributes, :provider_config) do
          [config] when is_map(config) ->
            PrismaticConversations.Providers.Registry.register_provider(module, config)

          _ ->
            :ok
        end

      _ ->
        :ok
    end
  end

  @valid_statuses [:production, :scaffold, :research, :import_only]

  @doc false
  @spec __validate_config__!(map()) :: :ok
  def __validate_config__!(config) do
    if !(Map.has_key?(config, :provider_id) and is_binary(config.provider_id)) do
      raise ArgumentError, "Provider configuration must include a string :provider_id"
    end

    if !(Map.has_key?(config, :provider) and is_binary(config.provider)) do
      raise ArgumentError, "Provider configuration must include a string :provider"
    end

    if !(Map.has_key?(config, :provider_variant) and is_binary(config.provider_variant)) do
      raise ArgumentError, "Provider configuration must include a string :provider_variant"
    end

    if Map.has_key?(config, :status) and config.status not in @valid_statuses do
      raise ArgumentError,
            "Provider :status must be one of #{inspect(@valid_statuses)}, got: #{inspect(config.status)}"
    end

    :ok
  end
end
