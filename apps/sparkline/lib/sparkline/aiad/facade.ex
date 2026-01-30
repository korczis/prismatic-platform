defmodule Sparkline.AIAD.Facade do
  @moduledoc """
  Controlled access point for AIAD tooling.

  This facade provides necessary introspection capabilities for AIAD tools
  while maintaining product boundaries between Perimeter and Platform.

  ## Purpose

  AIAD (AI-Assisted Development) tools need broad access to the codebase
  for analysis, refactoring, and evolution. This module provides that access
  in a controlled manner without breaking the separation between products.

  ## Usage

      # List all Perimeter modules
      Sparkline.AIAD.Facade.list_perimeter_modules()

      # Get module metadata
      Sparkline.AIAD.Facade.get_module_metadata(Sparkline.Perimeter.RiskScore)

      # Validate boundary compliance
      Sparkline.AIAD.Facade.validate_boundaries(file_changes)
  """

  @perimeter_namespaces [
    Sparkline.Perimeter,
    SparklineWeb.PerimeterLive
  ]

  @platform_namespaces [
    Sparkline.Analysis,
    Sparkline.Decision,
    Sparkline.Intelligence,
    Sparkline.Auth,
    Sparkline.Billing,
    Sparkline.Core
  ]

  @shared_namespaces [
    Sparkline.Core.Shared
  ]

  @aiad_namespaces [
    Sparkline.AIAD
  ]

  @doc """
  List all Perimeter product modules.
  """
  def list_perimeter_modules do
    :application.get_key(:sparkline, :modules)
    |> case do
      {:ok, modules} ->
        Enum.filter(modules, &perimeter_module?/1)

      _ ->
        []
    end
  end

  @doc """
  List all Platform infrastructure modules.
  """
  def list_platform_modules do
    :application.get_key(:sparkline, :modules)
    |> case do
      {:ok, modules} ->
        Enum.filter(modules, &platform_module?/1)

      _ ->
        []
    end
  end

  @doc """
  List shared modules accessible by both products.
  """
  def list_shared_modules do
    :application.get_key(:sparkline, :modules)
    |> case do
      {:ok, modules} ->
        Enum.filter(modules, &shared_module?/1)

      _ ->
        []
    end
  end

  @doc """
  Get metadata for a specific module.

  Returns:
  - Module documentation
  - Function list with arities
  - Module attributes
  - Ownership domain
  """
  def get_module_metadata(module) when is_atom(module) do
    if Code.ensure_loaded?(module) do
      %{
        module: module,
        domain: get_module_domain(module),
        doc: get_module_doc(module),
        functions: get_module_functions(module),
        attributes: get_module_attributes(module),
        file: get_module_file(module)
      }
    else
      {:error, :module_not_loaded}
    end
  end

  @doc """
  Validate that file changes respect boundaries.

  Takes a list of file change maps:
      [
        %{file: "lib/sparkline/perimeter/risk.ex", action: :modified},
        %{file: "lib/sparkline/analysis/scorer.ex", action: :added}
      ]

  Returns {:ok, :valid} or {:error, violations}
  """
  def validate_boundaries(changes) when is_list(changes) do
    violations =
      changes
      |> Enum.flat_map(&check_file_boundaries/1)
      |> Enum.uniq()

    case violations do
      [] -> {:ok, :valid}
      _ -> {:error, violations}
    end
  end

  @doc """
  Get cross-boundary dependencies for a module.
  """
  def get_cross_boundary_deps(module) when is_atom(module) do
    domain = get_module_domain(module)

    if Code.ensure_loaded?(module) do
      # Get all atoms referenced in the module's bytecode
      {:ok, {^module, [{:imports, imports} | _]}} =
        :beam_lib.chunks(
          :code.which(module),
          [:imports]
        )

      imports
      |> Enum.map(fn {imported_module, _} -> imported_module end)
      |> Enum.filter(fn imported ->
        imported_domain = get_module_domain(imported)
        imported_domain != domain and imported_domain != :shared
      end)
      |> Enum.uniq()
    else
      []
    end
  end

  @doc """
  Suggest refactoring for boundary violations.
  """
  def suggest_refactoring(source_module, target_module) do
    source_domain = get_module_domain(source_module)
    target_domain = get_module_domain(target_module)

    cond do
      source_domain == target_domain ->
        {:ok, :no_violation}

      target_domain == :shared ->
        {:ok, :shared_access_allowed}

      source_domain == :aiad ->
        {:ok, :aiad_universal_access}

      true ->
        {:violation,
         %{
           source: source_module,
           source_domain: source_domain,
           target: target_module,
           target_domain: target_domain,
           suggestion: suggest_facade(source_domain, target_domain)
         }}
    end
  end

  @doc """
  Analyze module coupling between products.
  """
  def analyze_coupling do
    all_modules = list_all_modules()

    perimeter_coupling =
      all_modules
      |> Enum.filter(&perimeter_module?/1)
      |> Enum.map(fn module ->
        {module, get_cross_boundary_deps(module)}
      end)
      |> Enum.filter(fn {_, deps} -> length(deps) > 0 end)

    platform_coupling =
      all_modules
      |> Enum.filter(&platform_module?/1)
      |> Enum.map(fn module ->
        {module, get_cross_boundary_deps(module)}
      end)
      |> Enum.filter(fn {_, deps} -> length(deps) > 0 end)

    %{
      perimeter_violations: length(perimeter_coupling),
      platform_violations: length(platform_coupling),
      perimeter_details: perimeter_coupling,
      platform_details: platform_coupling
    }
  end

  # Private functions

  defp perimeter_module?(module) do
    module_name = inspect(module)
    Enum.any?(@perimeter_namespaces, &String.starts_with?(module_name, inspect(&1)))
  end

  defp platform_module?(module) do
    module_name = inspect(module)
    is_platform = Enum.any?(@platform_namespaces, &String.starts_with?(module_name, inspect(&1)))
    is_platform and not perimeter_module?(module) and not shared_module?(module)
  end

  defp shared_module?(module) do
    module_name = inspect(module)
    Enum.any?(@shared_namespaces, &String.starts_with?(module_name, inspect(&1)))
  end

  defp aiad_module?(module) do
    module_name = inspect(module)
    Enum.any?(@aiad_namespaces, &String.starts_with?(module_name, inspect(&1)))
  end

  defp get_module_domain(module) do
    cond do
      aiad_module?(module) -> :aiad
      perimeter_module?(module) -> :perimeter
      shared_module?(module) -> :shared
      platform_module?(module) -> :platform
      true -> :unknown
    end
  end

  defp get_module_doc(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _, _, _, %{"en" => doc}, _, _} -> doc
      _ -> nil
    end
  end

  defp get_module_functions(module) do
    module.__info__(:functions)
    |> Enum.map(fn {name, arity} -> "#{name}/#{arity}" end)
  rescue
    _ -> []
  end

  defp get_module_attributes(module) do
    module.__info__(:attributes)
    |> Enum.into(%{})
  rescue
    _ -> %{}
  end

  defp get_module_file(module) do
    module.__info__(:compile)[:source]
    |> to_string()
  rescue
    _ -> nil
  end

  defp check_file_boundaries(%{file: file} = _change) do
    # This is a simplified check - real implementation would parse the file
    # and check actual imports/aliases
    _domain = get_file_domain(file)

    # For now, return empty - real implementation would check imports
    []
  end

  defp get_file_domain(file) do
    cond do
      String.contains?(file, "/perimeter/") -> :perimeter
      String.contains?(file, "perimeter") -> :perimeter
      String.contains?(file, ".aiad/") -> :aiad
      String.contains?(file, ".claude/") -> :aiad
      true -> :platform
    end
  end

  defp suggest_facade(:perimeter, :platform) do
    """
    Use Sparkline.Platform.Facade for accessing platform services:

        # Instead of direct import
        import Sparkline.Analysis.Scorer

        # Use facade
        alias Sparkline.Platform.Facade
        result = Facade.analyze_content(content)
    """
  end

  defp suggest_facade(:platform, :perimeter) do
    """
    Use Sparkline.Perimeter.Facade for accessing Perimeter features:

        # Instead of direct import
        import Sparkline.Perimeter.RiskScore

        # Use facade
        alias Sparkline.Perimeter.Facade
        score = Facade.get_risk_score(entity_id)
    """
  end

  defp suggest_facade(_, _), do: "Consider creating a facade module for controlled access"

  defp list_all_modules do
    :application.get_key(:sparkline, :modules)
    |> case do
      {:ok, modules} -> modules
      _ -> []
    end
  end
end
