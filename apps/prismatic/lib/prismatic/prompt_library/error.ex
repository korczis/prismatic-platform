defmodule Prismatic.PromptLibrary.Error do
  @moduledoc """
  Typed error struct for the canonical Prompt Library subsystem (Phase 1).

  Every recoverable failure in the Prompt Library domain is represented as a
  `%Prismatic.PromptLibrary.Error{}` value whose `code` is drawn from a closed
  set of atoms (`t:error_code/0`). Keeping the code set closed lets callers
  pattern-match exhaustively and lets tests assert that no stray/typo'd codes
  leak out of the domain.

  Provider-execution codes (Phase 3) are included now that real provider
  adapters (`Prismatic.PromptLibrary.Providers.*`) emit them; cache-layer codes
  remain deliberately unmodelled until there is a real caller.

  ## Fields

  - `:code` — closed-set atom classifying the failure (`t:error_code/0`)
  - `:message` — human-readable description (may be Czech for user-facing text)
  - `:details` — structured context map (e.g. offending variable name)
  - `:path` — optional data path the error refers to (e.g. `["variable_schema", "name"]`)
  - `:retryable?` — whether retrying the same operation could succeed
  - `:cause` — optional underlying error/exception that triggered this one
  """

  @typedoc """
  Closed set of Prompt Library domain error codes.

  Phase 1 domain codes plus Phase 3 provider-execution codes. Cache-layer codes
  remain excluded until there is a real caller.
  """
  @type error_code ::
          :not_found
          | :version_not_found
          | :invalid_status_transition
          | :invalid_variable_schema
          | :missing_variable
          | :unknown_variable
          | :invalid_variable
          | :template_parse_error
          | :template_render_error
          | :output_contract_error
          | :conflict
          | :import_invalid
          | :provider_not_configured
          | :provider_unavailable
          | :model_not_available
          | :rate_limited
          | :request_timeout
          | :provider_error
          | :response_parse_error
          | :evaluation_error
          # Phase 4 execution-engine codes (surgical additions; a later
          # reconciliation phase merges these with the provider track's codes).
          | :invalid_request
          | :response_validation_error
          # Phase 5 cache-layer code (surgical addition; reconciled later).
          | :cache_error
          # EvidenceWrapper code (surgical addition; mission §16.1).
          | :invalid_evidence_label

  @type t :: %__MODULE__{
          code: error_code(),
          message: String.t() | nil,
          details: map() | nil,
          path: [String.t() | atom()] | nil,
          retryable?: boolean(),
          cause: term() | nil
        }

  @enforce_keys [:code]
  defstruct [:code, :message, :details, :path, :cause, retryable?: false]

  @error_codes [
    :not_found,
    :version_not_found,
    :invalid_status_transition,
    :invalid_variable_schema,
    :missing_variable,
    :unknown_variable,
    :invalid_variable,
    :template_parse_error,
    :template_render_error,
    :output_contract_error,
    :conflict,
    :import_invalid,
    :provider_not_configured,
    :provider_unavailable,
    :model_not_available,
    :rate_limited,
    :request_timeout,
    :provider_error,
    :response_parse_error,
    :evaluation_error,
    # Phase 4 execution-engine codes (surgical additions).
    :invalid_request,
    :response_validation_error,
    # Phase 5 cache-layer code (surgical addition).
    :cache_error,
    # EvidenceWrapper code (surgical addition; mission §16.1).
    :invalid_evidence_label
  ]

  @doc """
  Returns the full closed set of valid error codes.

  Useful for tests and for defensive validation at domain boundaries.
  """
  @spec codes() :: [error_code(), ...]
  def codes, do: @error_codes

  @doc """
  Returns `true` when `code` is a member of the closed error-code set.
  """
  @spec valid_code?(term()) :: boolean()
  def valid_code?(code), do: code in @error_codes

  @doc """
  Constructs a `%Prismatic.PromptLibrary.Error{}`.

  `code` MUST be a member of the closed `t:error_code/0` set, otherwise this
  raises `ArgumentError` — an out-of-set code is a programmer error, never a
  runtime condition to be handled.

  ## Options

  - `:details` — structured context map (default `nil`)
  - `:path` — data path list (default `nil`)
  - `:retryable?` — boolean (default `false`)
  - `:cause` — underlying error/exception (default `nil`)

  ## Examples

      iex> err = Prismatic.PromptLibrary.Error.new(:missing_variable, "chybí proměnná", details: %{name: "topic"})
      iex> err.code
      :missing_variable
      iex> err.details
      %{name: "topic"}
      iex> err.retryable?
      false
  """
  @spec new(error_code(), String.t() | nil, keyword()) :: t()
  def new(code, message \\ nil, opts \\ []) when is_atom(code) and is_list(opts) do
    unless valid_code?(code) do
      raise ArgumentError,
            "unknown Prismatic.PromptLibrary.Error code #{inspect(code)}; " <>
              "must be one of #{inspect(@error_codes)}"
    end

    %__MODULE__{
      code: code,
      message: message,
      details: Keyword.get(opts, :details),
      path: Keyword.get(opts, :path),
      retryable?: Keyword.get(opts, :retryable?, false),
      cause: Keyword.get(opts, :cause)
    }
  end
end
