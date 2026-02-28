defmodule PrismaticManipulation.Variants.Behaviour do
  @moduledoc """
  Behaviour specification for manipulation variant implementations.

  All variants (WHITE, GRAY, BLACK) must implement this behaviour to ensure
  consistent operation authorization, detection, and post-processing.

  ## Implementing a Variant

      defmodule PrismaticManipulation.Variants.Custom do
        @behaviour PrismaticManipulation.Variants.Behaviour

        @impl true
        def variant_name, do: :custom

        @impl true
        def allowed_operations, do: [:detect, :protect]

        # ... implement all callbacks
      end

  """

  @doc """
  Returns the variant identifier atom.
  """
  @callback variant_name() :: :white | :gray | :black | atom()

  @doc """
  Returns list of operations allowed for this variant.
  """
  @callback allowed_operations() :: [atom()]

  @doc """
  Returns rate limit configuration for the variant.
  """
  @callback rate_limits() :: map()

  @doc """
  Authorize an operation for this variant.

  Returns authorization record on success, error tuple on failure.
  """
  @callback authorize(operation :: atom(), context :: map()) ::
              {:ok, authorization :: map()} | {:error, term()}

  @doc """
  Execute detection for this variant.

  May apply variant-specific preprocessing and result filtering.
  """
  @callback detect(content :: term(), opts :: keyword()) ::
              {:ok, map()} | {:error, term()}

  @doc """
  Post-process detection results for this variant.

  May add variant-specific metadata, sanitize results, or enhance with
  educational content.
  """
  @callback post_process(result :: map(), context :: map()) ::
              {:ok, map()} | {:error, term()}
end
