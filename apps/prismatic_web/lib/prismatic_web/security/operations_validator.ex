defmodule PrismaticWeb.Security.OperationsValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Operations Workflow Validation Module

  Provides secure operations workflow validation to prevent atom table
  exhaustion attacks from user-controlled operations parameters.

  ## Security Considerations

  Operations dashboards handle sensitive tactical and strategic workflows with
  user-controlled parameters including status, priority, taxonomy, classification,
  tabs, view modes, and user roles. This module prevents atom table exhaustion by
  validating all inputs against strict whitelists.

  ## Usage

      iex> alias PrismaticWeb.Security.OperationsValidator
      iex> OperationsValidator.validate_status("running")
      {:ok, :running}
      iex> OperationsValidator.validate_priority("high")
      {:ok, :high}

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :operations_validation]`
  """

  require Logger

  # Valid operation statuses
  @valid_statuses [
    "pending",
    "queued",
    "running",
    "paused",
    "completed",
    "failed",
    "cancelled",
    "timeout",
    "error"
  ]

  # Valid priority levels
  @valid_priorities [
    "low",
    "normal",
    "medium",
    "high",
    "critical",
    "urgent",
    "immediate"
  ]

  # Valid operation taxonomies/categories
  @valid_taxonomies [
    "strategic",
    "tactical",
    "operational",
    "intelligence",
    "analysis",
    "investigation",
    "reconnaissance",
    "surveillance",
    "cyber",
    "osint",
    "humint",
    "sigint",
    "defensive",
    "offensive",
    "covert",
    "overt"
  ]

  # Valid security classifications
  @valid_classifications [
    "unclassified",
    "confidential",
    "secret",
    "top_secret",
    "restricted",
    "internal",
    "public"
  ]

  # Valid operation tabs
  @valid_tabs [
    "overview",
    "details",
    "timeline",
    "logs",
    "metrics",
    "agents",
    "results",
    "config",
    "audit"
  ]

  # Valid view modes
  @valid_view_modes [
    "list",
    "grid",
    "table",
    "kanban",
    "timeline",
    "calendar",
    "map",
    "graph"
  ]

  # Valid user roles
  @valid_roles [
    "admin",
    "operator",
    "analyst",
    "investigator",
    "viewer",
    "guest",
    "commander",
    "supervisor",
    "agent"
  ]

  # Valid sort orders
  @valid_sort_orders [
    "asc",
    "desc",
    "ascending",
    "descending"
  ]

  @typedoc "Valid operation status atoms"
  @type status :: :pending | :queued | :running | :paused | :completed | :failed | :cancelled | :timeout | :error

  @typedoc "Valid priority atoms"
  @type priority :: :low | :normal | :medium | :high | :critical | :urgent | :immediate

  @typedoc "Valid taxonomy atoms"
  @type taxonomy ::
          :strategic
          | :tactical
          | :operational
          | :intelligence
          | :analysis
          | :investigation
          | :reconnaissance
          | :surveillance
          | :cyber
          | :osint
          | :humint
          | :sigint
          | :defensive
          | :offensive
          | :covert
          | :overt

  @typedoc "Valid classification atoms"
  @type classification :: :unclassified | :confidential | :secret | :top_secret | :restricted | :internal | :public

  @typedoc "Valid tab atoms"
  @type tab :: :overview | :details | :timeline | :logs | :metrics | :agents | :results | :config | :audit

  @typedoc "Valid view mode atoms"
  @type view_mode :: :list | :grid | :table | :kanban | :timeline | :calendar | :map | :graph

  @typedoc "Valid role atoms"
  @type role :: :admin | :operator | :analyst | :investigator | :viewer | :guest | :commander | :supervisor | :agent

  @typedoc "Valid sort order atoms"
  @type sort_order :: :asc | :desc | :ascending | :descending

  @doc """
  Validates an operation status string and safely converts to atom.
  """
  @spec validate_status(String.t()) :: {:ok, status()} | {:error, :invalid_status}
  def validate_status(status_string) when is_binary(status_string) do
    validate_atom(status_string, @valid_statuses, :status, :invalid_status)
  end

  def validate_status(_), do: {:error, :invalid_status}

  @doc """
  Validates a priority string and safely converts to atom.
  """
  @spec validate_priority(String.t()) :: {:ok, priority()} | {:error, :invalid_priority}
  def validate_priority(priority_string) when is_binary(priority_string) do
    validate_atom(priority_string, @valid_priorities, :priority, :invalid_priority)
  end

  def validate_priority(_), do: {:error, :invalid_priority}

  @doc """
  Validates a taxonomy string and safely converts to atom.
  """
  @spec validate_taxonomy(String.t()) :: {:ok, taxonomy()} | {:error, :invalid_taxonomy}
  def validate_taxonomy(taxonomy_string) when is_binary(taxonomy_string) do
    validate_atom(taxonomy_string, @valid_taxonomies, :taxonomy, :invalid_taxonomy)
  end

  def validate_taxonomy(_), do: {:error, :invalid_taxonomy}

  @doc """
  Validates a classification string and safely converts to atom.
  """
  @spec validate_classification(String.t()) :: {:ok, classification()} | {:error, :invalid_classification}
  def validate_classification(classification_string) when is_binary(classification_string) do
    validate_atom(classification_string, @valid_classifications, :classification, :invalid_classification)
  end

  def validate_classification(_), do: {:error, :invalid_classification}

  @doc """
  Validates a tab string and safely converts to atom.
  """
  @spec validate_tab(String.t()) :: {:ok, tab()} | {:error, :invalid_tab}
  def validate_tab(tab_string) when is_binary(tab_string) do
    validate_atom(tab_string, @valid_tabs, :tab, :invalid_tab)
  end

  def validate_tab(_), do: {:error, :invalid_tab}

  @doc """
  Validates a view mode string and safely converts to atom.
  """
  @spec validate_view_mode(String.t()) :: {:ok, view_mode()} | {:error, :invalid_view_mode}
  def validate_view_mode(mode_string) when is_binary(mode_string) do
    validate_atom(mode_string, @valid_view_modes, :view_mode, :invalid_view_mode)
  end

  def validate_view_mode(_), do: {:error, :invalid_view_mode}

  @doc """
  Validates a role string and safely converts to atom.
  """
  @spec validate_role(String.t()) :: {:ok, role()} | {:error, :invalid_role}
  def validate_role(role_string) when is_binary(role_string) do
    validate_atom(role_string, @valid_roles, :role, :invalid_role)
  end

  def validate_role(_), do: {:error, :invalid_role}

  @doc """
  Validates a sort order string and safely converts to atom.
  """
  @spec validate_sort_order(String.t()) :: {:ok, sort_order()} | {:error, :invalid_sort_order}
  def validate_sort_order(order_string) when is_binary(order_string) do
    validate_atom(order_string, @valid_sort_orders, :sort_order, :invalid_sort_order)
  end

  def validate_sort_order(_), do: {:error, :invalid_sort_order}

  # Private helper for consistent validation logic
  defp validate_atom(value, valid_list, type, error_atom) do
    if value in valid_list do
      atom = String.to_atom(value)

      :telemetry.execute(
        [:prismatic_web, :security, :operations_validation],
        %{count: 1},
        %{value: value, result: :valid, type: type}
      )

      {:ok, atom}
    else
      Logger.warning(
        "SECURITY: Invalid #{type} validation attempted",
        value: value,
        valid_values: valid_list,
        type: type
      )

      :telemetry.execute(
        [:prismatic_web, :security, :operations_validation],
        %{count: 1},
        %{value: value, result: :invalid, severity: :warning, type: type}
      )

      {:error, error_atom}
    end
  end

  # Fallback validation helpers
  @doc """
  Validates a status with fallback to default.
  """
  @spec validate_status_with_fallback(String.t(), status()) :: status()
  def validate_status_with_fallback(status_string, default_status)
      when is_binary(status_string) and is_atom(default_status) do
    case validate_status(status_string) do
      {:ok, status_atom} -> status_atom
      {:error, :invalid_status} -> default_status
    end
  end

  def validate_status_with_fallback(_, default_status) when is_atom(default_status), do: default_status

  @doc """
  Validates a view mode with fallback to default.
  """
  @spec validate_view_mode_with_fallback(String.t(), view_mode()) :: view_mode()
  def validate_view_mode_with_fallback(mode_string, default_mode) when is_binary(mode_string) and is_atom(default_mode) do
    case validate_view_mode(mode_string) do
      {:ok, mode_atom} -> mode_atom
      {:error, :invalid_view_mode} -> default_mode
    end
  end

  def validate_view_mode_with_fallback(_, default_mode) when is_atom(default_mode), do: default_mode

  @doc """
  Validates a tab with fallback to default.
  """
  @spec validate_tab_with_fallback(String.t(), tab()) :: tab()
  def validate_tab_with_fallback(tab_string, default_tab) when is_binary(tab_string) and is_atom(default_tab) do
    case validate_tab(tab_string) do
      {:ok, tab_atom} -> tab_atom
      {:error, :invalid_tab} -> default_tab
    end
  end

  def validate_tab_with_fallback(_, default_tab) when is_atom(default_tab), do: default_tab

  @doc """
  Validates a role with fallback to default.
  """
  @spec validate_role_with_fallback(String.t(), role()) :: role()
  def validate_role_with_fallback(role_string, default_role) when is_binary(role_string) and is_atom(default_role) do
    case validate_role(role_string) do
      {:ok, role_atom} -> role_atom
      {:error, :invalid_role} -> default_role
    end
  end

  def validate_role_with_fallback(_, default_role) when is_atom(default_role), do: default_role

  # Getters for valid values
  @doc "Returns the list of valid operation statuses."
  @spec valid_statuses() :: [String.t()]
  def valid_statuses, do: @valid_statuses

  @doc "Returns the list of valid priorities."
  @spec valid_priorities() :: [String.t()]
  def valid_priorities, do: @valid_priorities

  @doc "Returns the list of valid taxonomies."
  @spec valid_taxonomies() :: [String.t()]
  def valid_taxonomies, do: @valid_taxonomies

  @doc "Returns the list of valid classifications."
  @spec valid_classifications() :: [String.t()]
  def valid_classifications, do: @valid_classifications

  @doc "Returns the list of valid tabs."
  @spec valid_tabs() :: [String.t()]
  def valid_tabs, do: @valid_tabs

  @doc "Returns the list of valid view modes."
  @spec valid_view_modes() :: [String.t()]
  def valid_view_modes, do: @valid_view_modes

  @doc "Returns the list of valid roles."
  @spec valid_roles() :: [String.t()]
  def valid_roles, do: @valid_roles

  @doc "Returns the list of valid sort orders."
  @spec valid_sort_orders() :: [String.t()]
  def valid_sort_orders, do: @valid_sort_orders
end
