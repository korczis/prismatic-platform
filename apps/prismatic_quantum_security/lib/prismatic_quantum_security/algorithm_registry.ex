defmodule PrismaticQuantumSecurity.AlgorithmRegistry do
  @moduledoc """
  Algorithm Registry for self-registering post-quantum cryptographic algorithms.

  This GenServer maintains an ETS-based registry of quantum-safe algorithms
  that automatically register themselves via @after_compile hooks, similar to
  the pattern used in PrismaticAcademy.TopicRegistry and PrismaticDd.SourceRegistry.

  ## Registry Tables

  - `:pqc_algorithms` (set) - Primary algorithm lookup by slug
  - `:pqc_algorithm_index` (bag) - Secondary indexes by family, security level, standard

  ## Algorithm Discovery

  Algorithms self-register by using the `PrismaticQuantumSecurity.Algorithm` behaviour:

      defmodule PrismaticQuantumSecurity.Algorithms.Kyber768 do
        use PrismaticQuantumSecurity.Algorithm

        register_algorithm(%{
          slug: "kyber768",
          name: "CRYSTALS-Kyber-768",
          family: :kem,
          standard: :crystals_kyber,
          security_level: :level3,
          # ... complete config
        })

        @impl true
        def keypair, do: NIF.kyber768_keypair()
      end

  The `@after_compile` hook automatically inserts the algorithm into ETS.
  """

  use GenServer

  require Logger

  @table_name :pqc_algorithms
  @index_table_name :pqc_algorithm_index

  # Client API

  @doc """
  Start the algorithm registry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a new algorithm in the registry.

  Called automatically by the Algorithm behaviour's @after_compile hook.
  """
  @spec register(module(), map()) :: :ok
  def register(module, config) when is_atom(module) and is_map(config) do
    GenServer.call(__MODULE__, {:register, module, config}, 5_000)
  end

  @doc """
  Get an algorithm module by slug.

  ## Examples

      {:ok, Kyber768} = AlgorithmRegistry.get_algorithm("kyber768")
      {:error, :not_found} = AlgorithmRegistry.get_algorithm("invalid")
  """
  @spec get_algorithm(String.t()) :: {:ok, module()} | {:error, :not_found}
  def get_algorithm(slug) when is_binary(slug) do
    case :ets.lookup(@table_name, slug) do
      [{^slug, module, _config}] -> {:ok, module}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List all registered algorithms.

  ## Examples

      [
        %{slug: "kyber768", module: Kyber768, config: %{...}},
        %{slug: "dilithium3", module: Dilithium3, config: %{...}}
      ] = AlgorithmRegistry.list_algorithms()
  """
  @spec list_algorithms() :: [map()]
  def list_algorithms do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {slug, module, config} ->
      %{slug: slug, module: module, config: config}
    end)
  end

  @doc """
  List algorithms by family.

  ## Examples

      kem_algorithms = AlgorithmRegistry.list_by_family(:kem)
      signature_algorithms = AlgorithmRegistry.list_by_family(:signature)
  """
  @spec list_by_family(atom()) :: [map()]
  def list_by_family(family) do
    :ets.lookup(@index_table_name, {:family, family})
    |> Enum.map(fn {{:family, _family}, slug} ->
      {:ok, module} = get_algorithm(slug)
      config = get_config(slug)
      %{slug: slug, module: module, config: config}
    end)
  end

  @doc """
  List algorithms by security level.

  ## Examples

      level3_algorithms = AlgorithmRegistry.list_by_security_level(:level3)
  """
  @spec list_by_security_level(atom()) :: [map()]
  def list_by_security_level(security_level) do
    :ets.lookup(@index_table_name, {:security_level, security_level})
    |> Enum.map(fn {{:security_level, _level}, slug} ->
      {:ok, module} = get_algorithm(slug)
      config = get_config(slug)
      %{slug: slug, module: module, config: config}
    end)
  end

  @doc """
  Get algorithm recommendation for a specific use case.

  ## Use Cases

  - `:key_exchange` - Recommends Kyber KEM algorithms
  - `:authentication` - Recommends Dilithium signature algorithms
  - `:long_term_signatures` - Recommends SPHINCS+ hash-based signatures
  - `:compact_signatures` - Recommends FALCON signature algorithms

  ## Examples

      {:ok, "kyber768"} = AlgorithmRegistry.recommend(:key_exchange)
      {:ok, "dilithium3"} = AlgorithmRegistry.recommend(:authentication)
  """
  @spec recommend(atom()) :: {:ok, String.t()} | {:error, :no_algorithms_available}
  def recommend(use_case) do
    case get_recommendations_for_use_case(use_case) do
      [slug | _] -> {:ok, slug}
      [] -> {:error, :no_algorithms_available}
    end
  end

  @doc """
  Get algorithm configuration by slug.

  ## Examples

      %{family: :kem, security_level: :level3, ...} = AlgorithmRegistry.get_config("kyber768")
  """
  @spec get_config(String.t()) :: map() | nil
  def get_config(slug) when is_binary(slug) do
    case :ets.lookup(@table_name, slug) do
      [{^slug, _module, config}] -> config
      [] -> nil
    end
  end

  @doc """
  Count the number of registered algorithms.

  ## Examples

      8 = AlgorithmRegistry.algorithm_count()
  """
  @spec algorithm_count() :: non_neg_integer()
  def algorithm_count do
    :ets.info(@table_name, :size)
  end

  @doc """
  Update performance benchmark for an algorithm.

  Called by AlgorithmHealth GenServer after running benchmarks.
  """
  @spec update_benchmark(String.t(), map()) :: :ok
  def update_benchmark(slug, benchmark_results)
      when is_binary(slug) and is_map(benchmark_results) do
    GenServer.call(__MODULE__, {:update_benchmark, slug, benchmark_results}, 5_000)
  end

  @doc """
  Get registry statistics and health information.

  ## Examples

      %{
        total_algorithms: 8,
        algorithms_by_family: %{kem: 3, signature: 5},
        algorithms_by_security: %{level1: 3, level3: 3, level5: 2},
        last_updated: ~U[2024-03-12 10:30:00Z]
      } = AlgorithmRegistry.stats()
  """
  @spec stats() :: map()
  def stats do
    algorithms = list_algorithms()

    %{
      total_algorithms: length(algorithms),
      algorithms_by_family: count_by_family(algorithms),
      algorithms_by_security: count_by_security_level(algorithms),
      last_updated: DateTime.utc_now()
    }
  end

  # GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("[AlgorithmRegistry] Initializing quantum algorithm registry")

    # Create primary algorithm table
    @table_name = :ets.new(@table_name, [:named_table, :protected, :set])

    # Create secondary index table
    @index_table_name = :ets.new(@index_table_name, [:named_table, :protected, :bag])

    # Discover and register existing algorithms
    discover_algorithms()

    Logger.info(
      "[AlgorithmRegistry] Algorithm registry initialized with #{algorithm_count()} algorithms"
    )

    {:ok, %{started_at: DateTime.utc_now()}}
  end

  @impl GenServer
  def handle_call({:register, module, config}, _from, state) do
    case register_algorithm_internal(module, config) do
      :ok ->
        slug = Map.get(config, :slug, "unknown")

        Logger.debug("[AlgorithmRegistry] Registered algorithm: #{slug} (#{module})")

        :telemetry.execute(
          [:prismatic_quantum_security, :algorithm, :registered],
          %{count: 1},
          %{slug: slug, module: module, family: Map.get(config, :family)}
        )

        {:reply, :ok, state}

      {:error, reason} = error ->
        Logger.warning(
          "[AlgorithmRegistry] Failed to register algorithm #{module}: #{inspect(reason)}"
        )

        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:update_benchmark, slug, benchmark_results}, _from, state) do
    case :ets.lookup(@table_name, slug) do
      [{^slug, module, config}] ->
        updated_config = Map.put(config, :benchmark_results, benchmark_results)
        :ets.insert(@table_name, {slug, module, updated_config})

        Logger.debug(
          "[AlgorithmRegistry] Updated benchmark for #{slug}: #{inspect(benchmark_results)}"
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :algorithm_not_found}, state}
    end
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[AlgorithmRegistry] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Implementation

  defp discover_algorithms do
    # Get all modules for this application
    case Application.spec(:prismatic_quantum_security, :modules) do
      modules when is_list(modules) ->
        algorithm_modules =
          modules
          |> Enum.filter(&implements_algorithm_behaviour?/1)

        Logger.debug(
          "[AlgorithmRegistry] Discovered #{length(algorithm_modules)} algorithm modules"
        )

        Enum.each(algorithm_modules, &register_discovered_algorithm/1)

      nil ->
        Logger.warning("[AlgorithmRegistry] No modules found for algorithm discovery")
    end
  end

  defp implements_algorithm_behaviour?(module) do
    try do
      Code.ensure_loaded(module)
      behaviours = module.module_info(:attributes)[:behaviour] || []
      PrismaticQuantumSecurity.Algorithm in behaviours
    rescue
      _ -> false
    end
  end

  defp register_discovered_algorithm(module) do
    try do
      if function_exported?(module, :get_config, 0) do
        config = module.get_config()
        register_algorithm_internal(module, config)
      end
    rescue
      error ->
        Logger.warning(
          "[AlgorithmRegistry] Failed to register discovered algorithm #{module}: #{inspect(error)}"
        )
    end
  end

  defp register_algorithm_internal(module, config) do
    with {:ok, validated_config} <- validate_algorithm_config(config),
         slug <- Map.get(validated_config, :slug),
         :ok <- check_duplicate_slug(slug) do
      # Insert into main table
      :ets.insert(@table_name, {slug, module, validated_config})

      # Insert into index tables
      family = Map.get(validated_config, :family)
      security_level = Map.get(validated_config, :security_level)
      standard = Map.get(validated_config, :standard)

      :ets.insert(@index_table_name, {{:family, family}, slug})
      :ets.insert(@index_table_name, {{:security_level, security_level}, slug})
      :ets.insert(@index_table_name, {{:standard, standard}, slug})

      :ok
    end
  end

  defp validate_algorithm_config(config) when is_map(config) do
    required_fields = [:slug, :name, :family, :standard, :security_level]

    missing_fields = Enum.filter(required_fields, fn field -> not Map.has_key?(config, field) end)

    case missing_fields do
      [] -> {:ok, config}
      fields -> {:error, {:missing_fields, fields}}
    end
  end

  defp validate_algorithm_config(_), do: {:error, :invalid_config}

  defp check_duplicate_slug(slug) do
    case :ets.lookup(@table_name, slug) do
      [] -> :ok
      _ -> {:error, {:duplicate_slug, slug}}
    end
  end

  defp get_recommendations_for_use_case(:key_exchange) do
    list_by_family(:kem)
    |> Enum.filter(fn %{config: config} -> Map.get(config, :security_level) == :level3 end)
    |> Enum.map(fn %{slug: slug} -> slug end)
  end

  defp get_recommendations_for_use_case(:authentication) do
    list_by_family(:signature)
    |> Enum.filter(fn %{config: config} ->
      Map.get(config, :standard) == :crystals_dilithium and
        Map.get(config, :security_level) == :level3
    end)
    |> Enum.map(fn %{slug: slug} -> slug end)
  end

  defp get_recommendations_for_use_case(:long_term_signatures) do
    list_by_family(:hash_based)
    |> Enum.map(fn %{slug: slug} -> slug end)
  end

  defp get_recommendations_for_use_case(:compact_signatures) do
    list_by_family(:signature)
    |> Enum.filter(fn %{config: config} -> Map.get(config, :standard) == :falcon end)
    |> Enum.map(fn %{slug: slug} -> slug end)
  end

  defp get_recommendations_for_use_case(_), do: []

  defp count_by_family(algorithms) do
    algorithms
    |> Enum.group_by(fn %{config: config} -> Map.get(config, :family) end)
    |> Enum.into(%{}, fn {family, algos} -> {family, length(algos)} end)
  end

  defp count_by_security_level(algorithms) do
    algorithms
    |> Enum.group_by(fn %{config: config} -> Map.get(config, :security_level) end)
    |> Enum.into(%{}, fn {level, algos} -> {level, length(algos)} end)
  end
end
