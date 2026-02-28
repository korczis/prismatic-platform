defmodule PrismaticSafety.AtomSafety do
  @moduledoc """
  Bounded atom conversion infrastructure for memory-safe String-to-atom operations.

  ## Problem

  `String.to_atom/1` creates atoms that are never garbage collected. The BEAM VM
  has a hard limit of ~1,048,576 atoms. Unbounded atom creation from dynamic input
  (user params, API responses, JSON keys) can exhaust the atom table and crash the VM.

  ## Solution

  This module provides domain-specific allowlists and safe conversion functions
  that guarantee bounded atom creation. Every conversion is validated against
  a finite set of known-good atoms.

  ## Usage

      # Direct conversion with allowlist validation
      {:ok, :json} = AtomSafety.safe_to_atom("json", :export_formats)
      {:error, {:not_allowed, "xml"}} = AtomSafety.safe_to_atom("xml", :export_formats)

      # Conversion with default fallback
      :json = AtomSafety.safe_to_atom!("json", :export_formats, :json)
      :json = AtomSafety.safe_to_atom!("invalid", :export_formats, :json)

      # Atomize map keys safely (replaces recursive String.to_atom on JSON keys)
      %{name: "test", status: "active"} = AtomSafety.safe_atomize_keys(data, :json_keys)

  ## Architecture Decision

  See ADR-031 for the full rationale and enforcement policy.
  """

  require Logger

  # ===========================================================================
  # Domain Allowlists
  # ===========================================================================
  # Each domain defines a finite set of valid string-to-atom mappings.
  # Adding a new domain requires explicit registration here.
  # ===========================================================================

  @doc false
  @spec allowlists() :: %{atom() => %{String.t() => atom()}}
  def allowlists do
    %{
      # -----------------------------------------------------------------------
      # Runtime environment configuration (config/runtime.exs)
      # -----------------------------------------------------------------------
      runtime_env: %{
        "prod" => :prod,
        "dev" => :dev,
        "test" => :test,
        "staging" => :staging
      },

      # -----------------------------------------------------------------------
      # Export/audit formats (perimeter_controller, audit exports)
      # -----------------------------------------------------------------------
      export_formats: %{
        "json" => :json,
        "csv" => :csv,
        "pdf" => :pdf,
        "html" => :html,
        "markdown" => :markdown,
        "xml" => :xml
      },

      # -----------------------------------------------------------------------
      # Compliance frameworks (perimeter compliance assessment)
      # -----------------------------------------------------------------------
      compliance_frameworks: %{
        "nis2" => :nis2,
        "zkb" => :zkb,
        "gdpr" => :gdpr,
        "iso27001" => :iso27001,
        "nist" => :nist,
        "soc2" => :soc2,
        "pci_dss" => :pci_dss
      },

      # -----------------------------------------------------------------------
      # Perimeter asset types (assets_live, EASM dashboard)
      # -----------------------------------------------------------------------
      asset_types: %{
        "all" => :all,
        "domain" => :domain,
        "ip" => :ip,
        "certificate" => :certificate,
        "service" => :service,
        "cloud" => :cloud,
        "subdomain" => :subdomain,
        "email" => :email,
        "network" => :network
      },

      # -----------------------------------------------------------------------
      # Sort fields for asset/compliance views
      # -----------------------------------------------------------------------
      sort_fields: %{
        "name" => :name,
        "type" => :type,
        "status" => :status,
        "risk" => :risk,
        "score" => :score,
        "grade" => :grade,
        "severity" => :severity,
        "discovered_at" => :discovered_at,
        "updated_at" => :updated_at,
        "created_at" => :created_at,
        "priority" => :priority,
        "confidence" => :confidence
      },

      # -----------------------------------------------------------------------
      # Dashboard/LiveView tab names
      # -----------------------------------------------------------------------
      dashboard_tabs: %{
        "overview" => :overview,
        "assets" => :assets,
        "compliance" => :compliance,
        "monitoring" => :monitoring,
        "alerts" => :alerts,
        "settings" => :settings,
        "history" => :history,
        "details" => :details,
        "analytics" => :analytics,
        "risk" => :risk,
        "threats" => :threats,
        "vulnerabilities" => :vulnerabilities,
        "network" => :network,
        "certificates" => :certificates,
        "dns" => :dns,
        "summary" => :summary,
        "timeline" => :timeline
      },

      # -----------------------------------------------------------------------
      # Metrics system (history_manager, nabla_infinity_engine)
      # -----------------------------------------------------------------------
      metric_names: %{
        "quality_score" => :quality_score,
        "test_coverage" => :test_coverage,
        "compilation_warnings" => :compilation_warnings,
        "credo_violations" => :credo_violations,
        "dialyzer_errors" => :dialyzer_errors,
        "memory_safety" => :memory_safety,
        "performance" => :performance,
        "security" => :security,
        "reliability" => :reliability,
        "availability" => :availability,
        "latency" => :latency,
        "throughput" => :throughput,
        "error_rate" => :error_rate,
        "atom_count" => :atom_count,
        "process_count" => :process_count,
        "memory_usage" => :memory_usage,
        "cpu_usage" => :cpu_usage,
        "gc_count" => :gc_count,
        "io_input" => :io_input,
        "io_output" => :io_output,
        "run_queue" => :run_queue,
        "scheduler_utilization" => :scheduler_utilization,
        "ets_memory" => :ets_memory,
        "binary_memory" => :binary_memory,
        "atom_memory" => :atom_memory
      },

      # -----------------------------------------------------------------------
      # Evolution/evo_stats parameter names
      # -----------------------------------------------------------------------
      evo_parameter_names: %{
        "mutation_rate" => :mutation_rate,
        "crossover_rate" => :crossover_rate,
        "population_size" => :population_size,
        "selection_pressure" => :selection_pressure,
        "elite_count" => :elite_count,
        "diversity_weight" => :diversity_weight,
        "fitness_threshold" => :fitness_threshold,
        "convergence_delta" => :convergence_delta,
        "tournament_size" => :tournament_size,
        "learning_rate" => :learning_rate,
        "decay_rate" => :decay_rate,
        "temperature" => :temperature,
        "momentum" => :momentum,
        "dropout_rate" => :dropout_rate,
        "batch_size" => :batch_size
      },

      # -----------------------------------------------------------------------
      # Evil config: JSON data keys from priv/data/*.json
      # Bounded by the finite set of keys in the JSON schema
      # -----------------------------------------------------------------------
      evil_json_keys: %{
        "id" => :id,
        "name" => :name,
        "name_cs" => :name_cs,
        "category" => :category,
        "description" => :description,
        "exploitation_vectors" => :exploitation_vectors,
        "detection_markers" => :detection_markers,
        "linguistic_patterns" => :linguistic_patterns,
        "countermeasures" => :countermeasures,
        "severity_weight" => :severity_weight,
        "detection_difficulty" => :detection_difficulty,
        "attack_sequence" => :attack_sequence,
        "effectiveness_rating" => :effectiveness_rating,
        "behavioral_markers" => :behavioral_markers,
        "detection_strategies" => :detection_strategies,
        "linguistic_markers" => :linguistic_markers,
        "sub_patterns" => :sub_patterns,
        "indicators" => :indicators,
        "defense_mechanisms" => :defense_mechanisms,
        "research_context" => :research_context
      },

      # -----------------------------------------------------------------------
      # OSINT adapter names (blackboard_publisher)
      # Bounded by the finite set of umbrella adapter modules
      # -----------------------------------------------------------------------
      osint_adapter_names: %{
        "ares" => :ares,
        "cnb" => :cnb,
        "commercial_register" => :commercial_register,
        "court_cases" => :court_cases,
        "executors" => :executors,
        "podnikatel" => :podnikatel,
        "ebr" => :ebr,
        "hlidac_statu" => :hlidac_statu,
        "isir" => :isir,
        "cadastral" => :cadastral,
        "trade_register" => :trade_register,
        "sanctions" => :sanctions,
        "ofac" => :ofac,
        "eu_sanctions" => :eu_sanctions,
        "un_sanctions" => :un_sanctions
      },

      # -----------------------------------------------------------------------
      # Knowledge domains (LLM formatter path extraction)
      # -----------------------------------------------------------------------
      knowledge_domains: %{
        "general" => :general,
        "documentation" => :documentation,
        "architecture" => :architecture,
        "security" => :security,
        "testing" => :testing,
        "deployment" => :deployment,
        "monitoring" => :monitoring,
        "performance" => :performance,
        "compliance" => :compliance,
        "osint" => :osint,
        "evolution" => :evolution,
        "agents" => :agents,
        "storage" => :storage,
        "web" => :web,
        "api" => :api,
        "quality" => :quality,
        "safety" => :safety,
        "consciousness" => :consciousness,
        "epistemic" => :epistemic,
        "deduction" => :deduction
      },

      # -----------------------------------------------------------------------
      # Risk cache trend values
      # -----------------------------------------------------------------------
      risk_trends: %{
        "improving" => :improving,
        "stable" => :stable,
        "degrading" => :degrading,
        "unknown" => :unknown,
        "critical" => :critical
      },

      # -----------------------------------------------------------------------
      # Evaluator types (evo_stats_live)
      # -----------------------------------------------------------------------
      evaluator_types: %{
        "performance" => :performance,
        "risk_optimization" => :risk_optimization,
        "multi_objective" => :multi_objective,
        "fitness" => :fitness,
        "diversity" => :diversity,
        "convergence" => :convergence
      },

      # -----------------------------------------------------------------------
      # Virality scorer config platforms
      # -----------------------------------------------------------------------
      platform_names: %{
        "twitter" => :twitter,
        "facebook" => :facebook,
        "instagram" => :instagram,
        "linkedin" => :linkedin,
        "reddit" => :reddit,
        "tiktok" => :tiktok,
        "youtube" => :youtube,
        "threads" => :threads,
        "bluesky" => :bluesky,
        "mastodon" => :mastodon
      },

      # -----------------------------------------------------------------------
      # Mix task format options
      # -----------------------------------------------------------------------
      task_formats: %{
        "text" => :text,
        "json" => :json,
        "csv" => :csv,
        "markdown" => :markdown,
        "table" => :table
      }
    }
  end

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Safely converts a string to an atom using a domain-specific allowlist.

  Returns `{:ok, atom}` if the string is in the allowlist for the given domain,
  or `{:error, {:not_allowed, string}}` if not found.

  ## Parameters

    - `string` - The string to convert
    - `domain` - The allowlist domain to validate against

  ## Examples

      iex> PrismaticSafety.AtomSafety.safe_to_atom("json", :export_formats)
      {:ok, :json}

      iex> PrismaticSafety.AtomSafety.safe_to_atom("invalid", :export_formats)
      {:error, {:not_allowed, "invalid"}}

  """
  @spec safe_to_atom(String.t(), atom()) ::
          {:ok, atom()} | {:error, {:not_allowed, String.t()} | {:unknown_domain, atom()}}
  def safe_to_atom(string, domain) when is_binary(string) and is_atom(domain) do
    case get_allowlist(domain) do
      {:ok, allowlist} ->
        case Map.fetch(allowlist, string) do
          {:ok, atom} -> {:ok, atom}
          :error -> {:error, {:not_allowed, string}}
        end

      {:error, _} = error ->
        error
    end
  end

  def safe_to_atom(nil, _domain), do: {:error, {:not_allowed, "nil"}}
  def safe_to_atom(_non_string, _domain), do: {:error, {:not_allowed, "non_string_input"}}

  @doc """
  Converts a string to an atom using an allowlist, returning a default on failure.

  This is the most common pattern for LiveView event handlers and controller params
  where a sensible default exists.

  ## Examples

      iex> PrismaticSafety.AtomSafety.safe_to_atom!("json", :export_formats, :json)
      :json

      iex> PrismaticSafety.AtomSafety.safe_to_atom!("invalid", :export_formats, :json)
      :json

  """
  @spec safe_to_atom!(String.t(), atom(), atom()) :: atom()
  def safe_to_atom!(string, domain, default) when is_atom(default) do
    case safe_to_atom(string, domain) do
      {:ok, atom} -> atom
      {:error, _} -> default
    end
  end

  @doc """
  Safely atomizes map keys using a domain-specific allowlist.

  Keys not found in the allowlist are preserved as strings. Nested maps
  are recursively processed. Lists are mapped over.

  This replaces the common pattern of recursive `String.to_atom/1` on
  JSON-decoded data (e.g., `atomize_keys/1` in PrismaticEvil.Config).

  ## Examples

      iex> PrismaticSafety.AtomSafety.safe_atomize_keys(%{"name" => "test", "unknown" => 1}, :evil_json_keys)
      %{name: "test", "unknown" => 1}

  """
  @spec safe_atomize_keys(map(), atom()) :: map()
  def safe_atomize_keys(map, domain) when is_map(map) and is_atom(domain) do
    case get_allowlist(domain) do
      {:ok, allowlist} ->
        do_safe_atomize_keys(map, allowlist)

      {:error, _} ->
        # Unknown domain: return map unchanged
        map
    end
  end

  def safe_atomize_keys(value, _domain), do: value

  @doc """
  Converts a list of strings to atoms using an allowlist.
  Invalid strings are filtered out.

  ## Examples

      iex> PrismaticSafety.AtomSafety.safe_to_atoms(["nis2", "zkb", "invalid"], :compliance_frameworks)
      [:nis2, :zkb]

  """
  @spec safe_to_atoms([String.t()], atom()) :: [atom()]
  def safe_to_atoms(strings, domain) when is_list(strings) and is_atom(domain) do
    Enum.flat_map(strings, fn string ->
      case safe_to_atom(string, domain) do
        {:ok, atom} -> [atom]
        {:error, _} -> []
      end
    end)
  end

  @doc """
  Returns the allowlist for a given domain. Useful for validation and introspection.

  ## Examples

      iex> {:ok, allowlist} = PrismaticSafety.AtomSafety.get_allowlist(:export_formats)
      iex> Map.has_key?(allowlist, "json")
      true

  """
  @spec get_allowlist(atom()) ::
          {:ok, %{String.t() => atom()}} | {:error, {:unknown_domain, atom()}}
  def get_allowlist(domain) when is_atom(domain) do
    case Map.fetch(allowlists(), domain) do
      {:ok, allowlist} -> {:ok, allowlist}
      :error -> {:error, {:unknown_domain, domain}}
    end
  end

  @doc """
  Lists all registered domains.

  ## Examples

      iex> domains = PrismaticSafety.AtomSafety.domains()
      iex> :export_formats in domains
      true

  """
  @spec domains() :: [atom()]
  def domains do
    Map.keys(allowlists())
  end

  @doc """
  Checks if a string is allowed in a given domain.

  ## Examples

      iex> PrismaticSafety.AtomSafety.allowed?("json", :export_formats)
      true

      iex> PrismaticSafety.AtomSafety.allowed?("invalid", :export_formats)
      false

  """
  @spec allowed?(String.t(), atom()) :: boolean()
  def allowed?(string, domain) when is_binary(string) and is_atom(domain) do
    case safe_to_atom(string, domain) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Returns the total number of registered atoms across all domains.
  Useful for monitoring the bounded size of the allowlist system.

  ## Examples

      iex> PrismaticSafety.AtomSafety.total_registered_atoms() > 0
      true

  """
  @spec total_registered_atoms() :: non_neg_integer()
  def total_registered_atoms do
    allowlists()
    |> Map.values()
    |> Enum.map(&map_size/1)
    |> Enum.sum()
  end

  @doc """
  Returns atom table diagnostics for monitoring.

  ## Examples

      iex> diag = PrismaticSafety.AtomSafety.atom_table_diagnostics()
      iex> is_integer(diag.atom_count)
      true

  """
  @spec atom_table_diagnostics() :: %{
          atom_count: non_neg_integer(),
          atom_limit: non_neg_integer(),
          usage_ratio: float(),
          registered_allowlist_atoms: non_neg_integer(),
          status: :healthy | :warning | :critical | :emergency
        }
  def atom_table_diagnostics do
    atom_count = :erlang.system_info(:atom_count)
    atom_limit = :erlang.system_info(:atom_limit)
    usage_ratio = atom_count / atom_limit
    registered = total_registered_atoms()

    status =
      cond do
        usage_ratio >= 0.95 -> :emergency
        usage_ratio >= 0.85 -> :critical
        usage_ratio >= 0.75 -> :warning
        true -> :healthy
      end

    %{
      atom_count: atom_count,
      atom_limit: atom_limit,
      usage_ratio: Float.round(usage_ratio, 6),
      registered_allowlist_atoms: registered,
      status: status
    }
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp do_safe_atomize_keys(map, allowlist) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) ->
        atomized_key =
          case Map.fetch(allowlist, key) do
            {:ok, atom} -> atom
            :error -> key
          end

        {atomized_key, do_safe_atomize_keys(value, allowlist)}

      {key, value} ->
        {key, do_safe_atomize_keys(value, allowlist)}
    end)
  end

  defp do_safe_atomize_keys(list, allowlist) when is_list(list) do
    Enum.map(list, &do_safe_atomize_keys(&1, allowlist))
  end

  defp do_safe_atomize_keys(value, _allowlist), do: value
end
