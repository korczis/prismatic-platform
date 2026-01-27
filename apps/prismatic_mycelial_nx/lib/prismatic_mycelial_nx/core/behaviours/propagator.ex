defmodule PrismaticMycelialNx.Core.Behaviours.Propagator do
  @moduledoc """
  Behaviour for signal propagation through mycelial networks.

  Propagators handle the spreading of signals across the network,
  with domain adaptation and validation.

  ## Required Callbacks

  - `propagate/3` - Propagate signal to targets
  - `adapt/2` - Adapt signal for domain
  - `validate_target/2` - Validate if target can receive signal

  ## Propagation Model

  ```
       Source
         |
    [propagate]
         |
    +----+----+
    |    |    |
    v    v    v
   T1   T2   T3   (targets)
    |    |    |
  [adapt] [adapt] [adapt]
    |    |    |
    v    v    v
  Domain Domain Domain
    A     B     C
  ```

  ## Example Implementation

      defmodule MyApp.AlertPropagator do
        use PrismaticMycelialNx.Core.Behaviours.Propagator

        @impl true
        def propagate(signal, targets, opts) do
          timeout = Keyword.get(opts, :timeout, 5000)

          results =
            targets
            |> Enum.filter(&validate_target(signal, &1))
            |> Task.async_stream(fn target ->
                 domain = get_domain(target)
                 adapted = adapt(signal, domain)
                 deliver(adapted, target)
               end, timeout: timeout)
            |> Enum.map(&elem(&1, 1))

          {:ok, %{delivered: length(results), results: results}}
        end

        @impl true
        def adapt(signal, :osint) do
          %{signal | format: :osint_alert, priority: boost_priority(signal.priority)}
        end

        @impl true
        def adapt(signal, :nabla) do
          %{signal | format: :nabla_signal, metadata: enrich_metadata(signal)}
        end

        @impl true
        def validate_target(signal, target) do
          signal.strength >= target.min_signal_strength
        end
      end

  ## Flow Integration

      signals
      |> Flow.from_enumerable()
      |> Flow.flat_map(fn signal ->
           targets = resolve_targets(signal)
           {:ok, result} = MyPropagator.propagate(signal, targets, [])
           result.results
         end)
  """

  @type signal :: term()
  @type target :: term()
  @type domain :: atom()
  @type propagation_result :: %{
          delivered: non_neg_integer(),
          failed: non_neg_integer(),
          results: [term()]
        }

  @doc """
  Propagates a signal to targets.

  ## Parameters

  - `signal` - The signal to propagate
  - `targets` - List of target identifiers
  - `opts` - Propagation options:
    - `:timeout` - Per-target timeout
    - `:async` - Use async propagation
    - `:retry` - Retry failed deliveries

  ## Returns

  - `{:ok, result}` - Propagation result with delivery stats
  - `{:error, reason}` - Propagation failure
  """
  @callback propagate(signal(), targets :: [target()], opts :: keyword()) ::
              {:ok, propagation_result()} | {:error, term()}

  @doc """
  Adapts a signal for a specific domain.

  Different domains may require different signal formats,
  enriched metadata, or transformed content.

  ## Parameters

  - `signal` - The signal to adapt
  - `domain` - Target domain

  ## Returns

  - `{:ok, adapted_signal}` - Successfully adapted
  - `{:error, reason}` - Adaptation failed
  """
  @callback adapt(signal(), domain()) :: {:ok, signal()} | {:error, term()}

  @doc """
  Validates if a target can receive the signal.

  Use for filtering targets based on signal properties,
  permissions, or capacity.

  ## Parameters

  - `signal` - The signal
  - `target` - The potential target

  ## Returns

  Boolean indicating if target is valid.
  """
  @callback validate_target(signal(), target()) :: boolean()

  @doc """
  Injects default implementations when used.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMycelialNx.Core.Behaviours.Propagator

      @doc """
      Propagates signal asynchronously.

      Returns immediately with a reference that can be used
      to check status later.

      ## Parameters

      - `signal` - The signal to propagate
      - `targets` - List of targets
      - `opts` - Options (passed to propagate/3)

      ## Returns

      - `{:ok, ref}` - Async reference
      """
      @spec propagate_async(signal :: term(), targets :: [term()], opts :: keyword()) ::
              {:ok, reference()}
      def propagate_async(signal, targets, opts \\ []) do
        ref = make_ref()

        Task.start(fn ->
          result = propagate(signal, targets, opts)
          send(self(), {:propagation_result, ref, result})
        end)

        {:ok, ref}
      end

      @doc """
      Propagates with automatic domain resolution.

      Determines target domains automatically from targets.

      ## Parameters

      - `signal` - The signal to propagate
      - `targets` - List of targets (with domain info)
      - `opts` - Options

      ## Returns

      Same as propagate/3
      """
      @spec propagate_multi_domain(signal :: term(), targets :: [term()], opts :: keyword()) ::
              {:ok, map()} | {:error, term()}
      def propagate_multi_domain(signal, targets, opts \\ []) do
        # Group targets by domain
        by_domain =
          targets
          |> Enum.filter(&validate_target(signal, &1))
          |> Enum.group_by(&get_domain/1)

        # Propagate to each domain with adapted signal
        results =
          Enum.map(by_domain, fn {domain, domain_targets} ->
            case adapt(signal, domain) do
              {:ok, adapted} ->
                propagate(adapted, domain_targets, opts)

              {:error, reason} ->
                {:error, {:adaptation_failed, domain, reason}}
            end
          end)

        successful = Enum.filter(results, &match?({:ok, _}, &1))
        failed = Enum.filter(results, &match?({:error, _}, &1))

        {:ok,
         %{
           domains_reached: length(successful),
           domains_failed: length(failed),
           results: results
         }}
      end

      # Override to customize domain extraction
      defp get_domain(target) when is_map(target), do: Map.get(target, :domain, :default)
      defp get_domain(_target), do: :default

      defoverridable get_domain: 1
    end
  end
end
