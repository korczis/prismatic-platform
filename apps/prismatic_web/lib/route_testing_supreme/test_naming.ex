defmodule RouteTestingSupreme.TestNaming do
  @moduledoc """
  🏗️ ARCHER SUPREME DX - STANDARDIZOVANÉ POJMENOVÁNÍ TESTŮ

  Implementuje striktní naming conventions pro hierarchickou testovací strukturu.
  Každý test musí dodržovat standardy pro dlouhodobou udržitelnost.

  ## Naming Conventions

  ### Test Files
  - Unit testy: `{module_name}_test.exs`
  - Integration testy: `{feature_name}_integration_test.exs`
  - UI testy: `{page_name}_ui_test.exs`
  - E2E testy: `{journey_name}_e2e_test.exs`
  - Performance testy: `{component_name}_performance_test.exs`
  - Security testy: `{area_name}_security_test.exs`

  ### Test Modules
  - Unit: `ModuleNameTest`
  - Integration: `FeatureNameIntegrationTest`
  - UI: `PageNameUITest`
  - E2E: `JourneyNameE2ETest`
  - Performance: `ComponentNamePerformanceTest`
  - Security: `AreaNameSecurityTest`

  ### Test Functions
  - `test "action with condition returns expected_result"`
  - `test "integration: workflow_name scenario_description"`
  - `test "ui: component_name interaction_type outcome"`
  - `test "e2e: user_journey success_criteria"`
  - `test "perf: operation_name under load_conditions"`
  - `test "sec: attack_vector is defense_result"`

  ## Hierarchické Kategorie

  ### Unit Tests
  - `contexts/` - Business logika
  - `schemas/` - Datové struktury
  - `utilities/` - Pomocné funkce

  ### Integration Tests
  - `api/` - API endpoints
  - `workflows/` - Business workflows
  - `cross_domain/` - Mezidómové integrace

  ### UI Tests
  - `components/` - Komponenty
  - `pages/` - Stránky/Views
  - `interactions/` - User interactions

  ### E2E Tests
  - `user_journeys/` - Uživatelské cesty
  - `critical_paths/` - Kritické cesty
  - `regression/` - Regresní testy

  ### Performance Tests
  - `load/` - Zatěžovací testy
  - `stress/` - Stresové testy
  - `benchmarks/` - Benchmarky

  ### Security Tests
  - `auth/` - Autentizace
  - `injection/` - SQL/XSS injection
  - `access_control/` - Řízení přístupu
  """

  @unit_subcategories [:contexts, :schemas, :utilities]
  @integration_subcategories [:api, :workflows, :cross_domain]
  @ui_subcategories [:components, :pages, :interactions]
  @e2e_subcategories [:user_journeys, :critical_paths, :regression]
  @performance_subcategories [:load, :stress, :benchmarks]
  @security_subcategories [:auth, :injection, :access_control]

  @doc """
  Generuje správný název souboru pro unit test.
  """
  def context_test_file(module_name) do
    base_name = extract_base_name(module_name)
    "#{String.downcase(base_name)}_test.exs"
  end

  def schema_test_file(module_name) do
    base_name = extract_base_name(module_name)
    "#{String.downcase(base_name)}_test.exs"
  end

  def utility_test_file(module_name) do
    base_name = extract_base_name(module_name)
    "#{String.downcase(base_name)}_test.exs"
  end

  @doc """
  Generuje správný název souboru pro integration test.
  """
  def api_integration_test_file(controller_module) do
    controller_name = extract_controller_name(controller_module)
    "#{String.downcase(controller_name)}_api_integration_test.exs"
  end

  def workflow_integration_test_file(workflow_name) do
    "#{String.downcase(workflow_name)}_workflow_integration_test.exs"
  end

  def cross_domain_integration_test_file(domain1, domain2) do
    "#{String.downcase(domain1)}_#{String.downcase(domain2)}_integration_test.exs"
  end

  @doc """
  Generuje správný název souboru pro UI test.
  """
  def liveview_test_file(liveview_module) do
    page_name = extract_liveview_name(liveview_module)
    "#{String.downcase(page_name)}_ui_test.exs"
  end

  def component_ui_test_file(component_module) do
    component_name = extract_component_name(component_module)
    "#{String.downcase(component_name)}_component_ui_test.exs"
  end

  def interaction_ui_test_file(interaction_name) do
    "#{String.downcase(interaction_name)}_interaction_ui_test.exs"
  end

  @doc """
  Generuje správný název souboru pro E2E test.
  """
  def journey_test_file(journey_name) do
    "#{String.downcase(journey_name)}_journey_e2e_test.exs"
  end

  def critical_path_test_file(path_name) do
    "#{String.downcase(path_name)}_critical_path_e2e_test.exs"
  end

  def regression_test_file(feature_name) do
    "#{String.downcase(feature_name)}_regression_e2e_test.exs"
  end

  @doc """
  Generuje správný název souboru pro performance test.
  """
  def performance_test_file(module_name) do
    base_name = extract_base_name(module_name)
    "#{String.downcase(base_name)}_performance_test.exs"
  end

  def load_test_file(component_name) do
    "#{String.downcase(component_name)}_load_performance_test.exs"
  end

  def stress_test_file(component_name) do
    "#{String.downcase(component_name)}_stress_performance_test.exs"
  end

  def benchmark_test_file(operation_name) do
    "#{String.downcase(operation_name)}_benchmark_performance_test.exs"
  end

  @doc """
  Generuje správný název souboru pro security test.
  """
  def security_test_file(module_name) do
    base_name = extract_base_name(module_name)
    "#{String.downcase(base_name)}_security_test.exs"
  end

  def auth_security_test_file(auth_area) do
    "#{String.downcase(auth_area)}_auth_security_test.exs"
  end

  def injection_security_test_file(endpoint_name) do
    "#{String.downcase(endpoint_name)}_injection_security_test.exs"
  end

  def access_control_security_test_file(resource_name) do
    "#{String.downcase(resource_name)}_access_control_security_test.exs"
  end

  @doc """
  Generuje správný název test modulu.
  """
  def test_module_name(module_name, category, subcategory \\ nil) do
    base_name = extract_base_name(module_name)

    case category do
      :unit ->
        "#{base_name}Test"

      :integration ->
        suffix = if subcategory, do: "#{capitalize(subcategory)}", else: ""
        "#{base_name}#{suffix}IntegrationTest"

      :ui ->
        suffix = if subcategory, do: "#{capitalize(subcategory)}", else: ""
        "#{base_name}#{suffix}UITest"

      :e2e ->
        suffix = if subcategory, do: "#{capitalize(subcategory)}", else: ""
        "#{base_name}#{suffix}E2ETest"

      :performance ->
        suffix = if subcategory, do: "#{capitalize(subcategory)}", else: ""
        "#{base_name}#{suffix}PerformanceTest"

      :security ->
        suffix = if subcategory, do: "#{capitalize(subcategory)}", else: ""
        "#{base_name}#{suffix}SecurityTest"
    end
  end

  @doc """
  Generuje správný název test funkce.
  """
  def test_function_name(category, action, scenario, expected_result) do
    case category do
      :unit ->
        "test \"#{action} #{scenario} #{expected_result}\""

      :integration ->
        "test \"integration: #{action} #{scenario} #{expected_result}\""

      :ui ->
        "test \"ui: #{action} #{scenario} #{expected_result}\""

      :e2e ->
        "test \"e2e: #{action} #{scenario} #{expected_result}\""

      :performance ->
        "test \"perf: #{action} under #{scenario} #{expected_result}\""

      :security ->
        "test \"sec: #{action} #{scenario} is #{expected_result}\""
    end
  end

  @doc """
  Validuje, zda název souboru dodržuje conventions.
  """
  def follows_convention?(file_path, category) do
    file_name = Path.basename(file_path)
    dir_path = Path.dirname(file_path)

    # Check file extension
    if String.ends_with?(file_name, ".exs") do
      # Check category-specific conventions
      case category do
        :unit ->
          validates_unit_convention?(file_name, dir_path)

        :integration ->
          validates_integration_convention?(file_name, dir_path)

        :ui ->
          validates_ui_convention?(file_name, dir_path)

        :e2e ->
          validates_e2e_convention?(file_name, dir_path)

        :performance ->
          validates_performance_convention?(file_name, dir_path)

        :security ->
          validates_security_convention?(file_name, dir_path)

        _ ->
          false
      end
    else
      false
    end
  end

  @doc """
  Navrhne správný název pro soubor, který nedodržuje conventions.
  """
  def suggest_correct_name(file_path) do
    category = determine_category_from_path(file_path)
    current_name = Path.basename(file_path, ".exs")

    suggested_name =
      case category do
        :unit ->
          if String.ends_with?(current_name, "_test") do
            current_name <> ".exs"
          else
            current_name <> "_test.exs"
          end

        :integration ->
          if String.contains?(current_name, "integration") do
            current_name <> ".exs"
          else
            String.replace(current_name, "_test", "_integration_test") <> ".exs"
          end

        :ui ->
          if String.contains?(current_name, "ui") do
            current_name <> ".exs"
          else
            String.replace(current_name, "_test", "_ui_test") <> ".exs"
          end

        :e2e ->
          if String.contains?(current_name, "e2e") do
            current_name <> ".exs"
          else
            String.replace(current_name, "_test", "_e2e_test") <> ".exs"
          end

        :performance ->
          if String.contains?(current_name, "performance") do
            current_name <> ".exs"
          else
            String.replace(current_name, "_test", "_performance_test") <> ".exs"
          end

        :security ->
          if String.contains?(current_name, "security") do
            current_name <> ".exs"
          else
            String.replace(current_name, "_test", "_security_test") <> ".exs"
          end

        _ ->
          current_name <> "_test.exs"
      end

    Path.join(Path.dirname(file_path), suggested_name)
  end

  @doc """
  Generuje celou hierarchickou strukturu pro modul.
  """
  def generate_test_file_structure(module_info) do
    base_name = extract_base_name(module_info.module)

    %{
      unit: generate_unit_structure(base_name, module_info),
      integration: generate_integration_structure(base_name, module_info),
      ui: generate_ui_structure(base_name, module_info),
      e2e: generate_e2e_structure(base_name, module_info),
      performance: generate_performance_structure(base_name, module_info),
      security: generate_security_structure(base_name, module_info)
    }
  end

  @doc """
  Validuje celkovou konzistenci naming conventions v projektu.
  """
  def validate_project_naming_consistency do
    test_files = list_test_files_via_git("test")

    violations =
      Enum.flat_map(test_files, fn file ->
        category = determine_category_from_path(file)

        if follows_convention?(file, category) do
          []
        else
          [
            %{
              file: file,
              category: category,
              violation: :naming_convention,
              suggested: suggest_correct_name(file)
            }
          ]
        end
      end)

    inconsistencies = detect_naming_inconsistencies(test_files)

    %{
      total_files: length(test_files),
      violations: length(violations),
      inconsistencies: length(inconsistencies),
      compliance_rate: (length(test_files) - length(violations)) / length(test_files) * 100,
      details: violations ++ inconsistencies
    }
  end

  # ============================================================================
  # PRIVATE HELPER FUNCTIONS
  # ============================================================================

  defp extract_base_name(module_name) when is_atom(module_name) do
    module_name
    |> Atom.to_string()
    |> String.split(".")
    |> List.last()
  end

  defp extract_base_name(module_name) when is_binary(module_name) do
    module_name
    |> String.split(".")
    |> List.last()
  end

  defp extract_controller_name(controller_module) do
    controller_module
    |> extract_base_name()
    |> String.replace("Controller", "")
  end

  defp extract_liveview_name(liveview_module) do
    liveview_module
    |> extract_base_name()
    |> String.replace("Live", "")
  end

  defp extract_component_name(component_module) do
    component_module
    |> extract_base_name()
    |> String.replace("Component", "")
  end

  defp capitalize(atom_or_string) do
    atom_or_string
    |> to_string()
    |> String.capitalize()
  end

  defp validates_unit_convention?(file_name, dir_path) do
    # Must end with _test.exs
    ends_with_test = String.ends_with?(file_name, "_test.exs")

    # Must be in appropriate subdirectory
    valid_subdir =
      Enum.any?(@unit_subcategories, fn subdir ->
        String.contains?(dir_path, "/#{subdir}/")
      end)

    ends_with_test and valid_subdir
  end

  defp validates_integration_convention?(file_name, dir_path) do
    # Must contain "integration" and end with _test.exs
    has_integration = String.contains?(file_name, "integration")
    ends_with_test = String.ends_with?(file_name, "_test.exs")

    # Must be in appropriate subdirectory
    valid_subdir =
      Enum.any?(@integration_subcategories, fn subdir ->
        String.contains?(dir_path, "/#{subdir}/")
      end)

    has_integration and ends_with_test and valid_subdir
  end

  defp validates_ui_convention?(file_name, dir_path) do
    # Must contain "ui" and end with _test.exs
    has_ui = String.contains?(file_name, "ui")
    ends_with_test = String.ends_with?(file_name, "_test.exs")

    # Must be in appropriate subdirectory
    valid_subdir =
      Enum.any?(@ui_subcategories, fn subdir ->
        String.contains?(dir_path, "/#{subdir}/")
      end)

    has_ui and ends_with_test and valid_subdir
  end

  defp validates_e2e_convention?(file_name, dir_path) do
    # Must contain "e2e" and end with _test.exs
    has_e2e = String.contains?(file_name, "e2e")
    ends_with_test = String.ends_with?(file_name, "_test.exs")

    # Must be in appropriate subdirectory
    valid_subdir =
      Enum.any?(@e2e_subcategories, fn subdir ->
        String.contains?(dir_path, "/#{subdir}/")
      end)

    has_e2e and ends_with_test and valid_subdir
  end

  defp validates_performance_convention?(file_name, dir_path) do
    # Must contain "performance" and end with _test.exs
    has_performance = String.contains?(file_name, "performance")
    ends_with_test = String.ends_with?(file_name, "_test.exs")

    # Must be in appropriate subdirectory
    valid_subdir =
      Enum.any?(@performance_subcategories, fn subdir ->
        String.contains?(dir_path, "/#{subdir}/")
      end)

    has_performance and ends_with_test and valid_subdir
  end

  defp validates_security_convention?(file_name, dir_path) do
    # Must contain "security" and end with _test.exs
    has_security = String.contains?(file_name, "security")
    ends_with_test = String.ends_with?(file_name, "_test.exs")

    # Must be in appropriate subdirectory
    valid_subdir =
      Enum.any?(@security_subcategories, fn subdir ->
        String.contains?(dir_path, "/#{subdir}/")
      end)

    has_security and ends_with_test and valid_subdir
  end

  defp determine_category_from_path(file_path) do
    cond do
      String.contains?(file_path, "test/unit") -> :unit
      String.contains?(file_path, "test/integration") -> :integration
      String.contains?(file_path, "test/ui") -> :ui
      String.contains?(file_path, "test/e2e") -> :e2e
      String.contains?(file_path, "test/performance") -> :performance
      String.contains?(file_path, "test/security") -> :security
      true -> :unknown
    end
  end

  defp generate_unit_structure(base_name, module_info) do
    subcategory = determine_unit_subcategory(module_info.type)

    %{
      file_path: "test/unit/#{subcategory}/#{String.downcase(base_name)}_test.exs",
      module_name: "#{base_name}Test",
      subcategory: subcategory
    }
  end

  defp generate_integration_structure(base_name, module_info) do
    subcategory = determine_integration_subcategory(module_info.type)

    %{
      file_path: "test/integration/#{subcategory}/#{String.downcase(base_name)}_integration_test.exs",
      module_name: "#{base_name}IntegrationTest",
      subcategory: subcategory
    }
  end

  defp generate_ui_structure(base_name, module_info) do
    if module_info.type in [:liveview, :component] do
      subcategory = determine_ui_subcategory(module_info.type)

      %{
        file_path: "test/ui/#{subcategory}/#{String.downcase(base_name)}_ui_test.exs",
        module_name: "#{base_name}UITest",
        subcategory: subcategory
      }
    end
  end

  defp generate_e2e_structure(base_name, module_info) do
    if module_info.type in [:user_journey, :critical_path] do
      subcategory = determine_e2e_subcategory(module_info.type)

      %{
        file_path: "test/e2e/#{subcategory}/#{String.downcase(base_name)}_e2e_test.exs",
        module_name: "#{base_name}E2ETest",
        subcategory: subcategory
      }
    end
  end

  defp generate_performance_structure(base_name, module_info) do
    if should_have_performance_tests?(module_info.type) do
      subcategory = determine_performance_subcategory(module_info.type)

      %{
        file_path: "test/performance/#{subcategory}/#{String.downcase(base_name)}_performance_test.exs",
        module_name: "#{base_name}PerformanceTest",
        subcategory: subcategory
      }
    end
  end

  defp generate_security_structure(base_name, module_info) do
    if should_have_security_tests?(module_info.type) do
      subcategory = determine_security_subcategory(module_info.type)

      %{
        file_path: "test/security/#{subcategory}/#{String.downcase(base_name)}_security_test.exs",
        module_name: "#{base_name}SecurityTest",
        subcategory: subcategory
      }
    end
  end

  defp determine_unit_subcategory(type) do
    case type do
      :context -> :contexts
      :schema -> :schemas
      _ -> :utilities
    end
  end

  defp determine_integration_subcategory(type) do
    case type do
      :api_controller -> :api
      :workflow -> :workflows
      _ -> :cross_domain
    end
  end

  defp determine_ui_subcategory(type) do
    case type do
      :component -> :components
      :liveview -> :pages
      _ -> :interactions
    end
  end

  defp determine_e2e_subcategory(type) do
    case type do
      :user_journey -> :user_journeys
      :critical_path -> :critical_paths
      _ -> :regression
    end
  end

  defp determine_performance_subcategory(type) do
    case type do
      :api_controller -> :load
      :critical_operation -> :stress
      _ -> :benchmarks
    end
  end

  defp determine_security_subcategory(type) do
    case type do
      :auth_controller -> :auth
      :api_controller -> :injection
      _ -> :access_control
    end
  end

  defp should_have_performance_tests?(type) do
    type in [:api_controller, :liveview, :critical_operation, :workflow]
  end

  defp should_have_security_tests?(type) do
    type in [:api_controller, :auth_controller, :liveview, :critical_resource]
  end

  defp detect_naming_inconsistencies(test_files) do
    # Group files by similar patterns and detect inconsistencies
    grouped_files =
      Enum.group_by(test_files, fn file ->
        file
        |> Path.basename(".exs")
        |> String.replace(~r/_test$/, "")
        |> String.replace(~r/_integration$/, "")
        |> String.replace(~r/_ui$/, "")
        |> String.replace(~r/_e2e$/, "")
        |> String.replace(~r/_performance$/, "")
        |> String.replace(~r/_security$/, "")
      end)

    Enum.flat_map(grouped_files, fn {base_pattern, files} ->
      if length(files) > 1 do
        # Check if all files in group follow consistent naming
        patterns =
          Enum.map(files, fn file ->
            Path.basename(file, ".exs")
          end)

        if has_naming_inconsistency?(patterns) do
          [
            %{
              base_pattern: base_pattern,
              files: files,
              issue: :inconsistent_naming,
              suggestion: suggest_consistent_naming(files)
            }
          ]
        else
          []
        end
      else
        []
      end
    end)
  end

  defp has_naming_inconsistency?(patterns) do
    # Check if patterns are inconsistent (e.g., some use underscore, some don't)
    conventions =
      Enum.map(patterns, fn pattern ->
        cond do
          String.ends_with?(pattern, "_test") -> :basic
          String.contains?(pattern, "_integration_test") -> :integration
          String.contains?(pattern, "_ui_test") -> :ui
          String.contains?(pattern, "_e2e_test") -> :e2e
          String.contains?(pattern, "_performance_test") -> :performance
          String.contains?(pattern, "_security_test") -> :security
          true -> :unknown
        end
      end)

    # Inconsistency if same base pattern has different conventions
    length(Enum.uniq(conventions)) > 1
  end

  defp suggest_consistent_naming(files) do
    # Suggest consistent naming based on majority or best practice
    base_name =
      files
      |> List.first()
      |> Path.basename(".exs")
      |> String.replace(~r/_.*_test$/, "")
      |> String.replace(~r/_test$/, "")

    %{
      unit: "#{base_name}_test.exs",
      integration: "#{base_name}_integration_test.exs",
      ui: "#{base_name}_ui_test.exs",
      e2e: "#{base_name}_e2e_test.exs",
      performance: "#{base_name}_performance_test.exs",
      security: "#{base_name}_security_test.exs"
    }
  end

  defp list_test_files_via_git(base_path) do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path <> "/"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.ends_with?(&1, ".exs"))

      _ ->
        []
    end
  end
end
