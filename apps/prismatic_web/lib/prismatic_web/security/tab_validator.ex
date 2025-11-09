defmodule PrismaticWeb.Security.TabValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Tab Type Validation Module

  Provides secure tab type validation to prevent atom table exhaustion attacks
  from user-controlled tab navigation parameters across LiveView interfaces.

  ## Security Considerations

  Tab parameters are user-controlled navigation elements that can be manipulated
  via URL fragments, form submissions, or JavaScript events. This module prevents
  atom table exhaustion by validating against a strict whitelist before atom conversion.

  ## Usage

      iex> alias PrismaticWeb.Security.TabValidator
      iex> TabValidator.validate("details")
      {:ok, :details}
      iex> TabValidator.validate("malicious_tab")
      {:error, :invalid_tab}

  ## Tab Categories

  The validator includes tabs across different UI contexts:
  - **Prompt Management**: details, edit, test, versions, analytics
  - **System Navigation**: overview, settings, logs, health, metrics
  - **Data Views**: list, grid, timeline, chart, raw
  - **Admin Interfaces**: users, roles, permissions, audit

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :tab_validation]`
  """

  require Logger

  # Whitelist of legitimate tab types used across LiveView interfaces.
  # Organized by category for maintainability and security audit.
  @valid_tabs [
    # Prompt Management tabs
    "details",
    "edit",
    "test",
    "versions",
    "analytics",

    # System Navigation tabs
    "overview",
    "settings",
    "logs",
    "health",
    "metrics",
    "status",
    "config",

    # Data View tabs
    "list",
    "grid",
    "table",
    "timeline",
    "chart",
    "raw",
    "export",

    # Admin Interface tabs
    "users",
    "roles",
    "permissions",
    "audit",
    "security",

    # Development tabs
    "code",
    "docs",
    "api",
    "debug",
    "tools"
  ]

  @typedoc "Valid tab type atoms"
  @type tab_type ::
          :details
          | :edit
          | :test
          | :versions
          | :analytics
          | :overview
          | :settings
          | :logs
          | :health
          | :metrics
          | :status
          | :config
          | :list
          | :grid
          | :table
          | :timeline
          | :chart
          | :raw
          | :export
          | :users
          | :roles
          | :permissions
          | :audit
          | :security
          | :code
          | :docs
          | :api
          | :debug
          | :tools

  @doc """
  Validates a tab string and safely converts to atom.

  Returns `{:ok, atom}` for valid tabs, `{:error, :invalid_tab}` otherwise.

  ## Examples

      iex> TabValidator.validate("details")
      {:ok, :details}

      iex> TabValidator.validate("malicious_input")
      {:error, :invalid_tab}
  """
  @spec validate(String.t()) :: {:ok, tab_type()} | {:error, :invalid_tab}
  def validate(tab_string) when is_binary(tab_string) do
    if tab_string in @valid_tabs do
      # Safe to convert - tab is whitelisted
      # Use String.to_atom/1 for whitelisted values only (bounded atom creation)
      atom = String.to_atom(tab_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :tab_validation],
        %{count: 1},
        %{tab: tab_string, result: :valid}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown tab types
      Logger.warning(
        "SECURITY: Invalid tab validation attempted",
        tab: tab_string,
        valid_tabs: @valid_tabs
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :tab_validation],
        %{count: 1},
        %{tab: tab_string, result: :invalid, severity: :warning}
      )

      {:error, :invalid_tab}
    end
  end

  def validate(_), do: {:error, :invalid_tab}

  @doc """
  Returns the list of valid tab types.

  ## Examples

      iex> TabValidator.valid_types()
      ["details", "edit", "test", ...]
  """
  @spec valid_types() :: [String.t()]
  def valid_types, do: @valid_tabs

  @doc """
  Validates a tab with fallback to default.

  Returns the validated atom for valid tabs, or the default atom for invalid ones.

  ## Examples

      iex> TabValidator.validate_with_fallback("details", :overview)
      :details

      iex> TabValidator.validate_with_fallback("invalid", :overview)
      :overview
  """
  @spec validate_with_fallback(String.t(), tab_type()) :: tab_type()
  def validate_with_fallback(tab_string, default_tab) when is_binary(tab_string) and is_atom(default_tab) do
    case validate(tab_string) do
      {:ok, tab_atom} -> tab_atom
      {:error, :invalid_tab} -> default_tab
    end
  end

  def validate_with_fallback(_, default_tab) when is_atom(default_tab), do: default_tab

  @doc """
  Validates multiple tabs at once.

  Returns `{:ok, [atom]}` if all are valid, `{:error, invalid_tabs}` otherwise.

  ## Examples

      iex> TabValidator.validate_multiple(["details", "edit"])
      {:ok, [:details, :edit]}

      iex> TabValidator.validate_multiple(["details", "invalid"])
      {:error, ["invalid"]}
  """
  @spec validate_multiple([String.t()]) :: {:ok, [tab_type()]} | {:error, [String.t()]}
  def validate_multiple(tab_strings) when is_list(tab_strings) do
    results = Enum.map(tab_strings, &validate/1)

    case Enum.split_with(results, &match?({:ok, _}, &1)) do
      {valid_results, []} ->
        atoms = Enum.map(valid_results, fn {:ok, atom} -> atom end)
        {:ok, atoms}

      {_valid, _invalid_results} ->
        invalid_tabs =
          tab_strings
          |> Enum.zip(results)
          |> Enum.filter(fn {_tab, result} -> match?({:error, _}, result) end)
          |> Enum.map(fn {tab, _result} -> tab end)

        {:error, invalid_tabs}
    end
  end

  def validate_multiple(_), do: {:error, :invalid_input}
end
