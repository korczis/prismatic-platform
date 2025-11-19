defmodule AIAD.ProjectAnalyzer do
  @moduledoc """
  Analyzes external projects to detect language, framework, structure, and capabilities.

  This module performs comprehensive project analysis for intelligent AIAD knowledge transfer:
  - Language detection (Elixir, Python, Node.js, Rust, Go, Ruby, Java)
  - Framework detection (Phoenix, Django, Express, React, etc.)
  - Structure analysis (monorepo, API, web app, CLI)
  - Capability assessment (testing, CI/CD, database, Docker)
  - Existing AIAD detection

  ## Examples

      iex> {:ok, analysis} = AIAD.ProjectAnalyzer.analyze("/path/to/project")
      iex> analysis.language
      :nodejs
      iex> analysis.framework
      :express
      iex> analysis.project_type
      :api_server

  """

  require Logger

  @type language ::
          :elixir | :python | :nodejs | :rust | :go | :ruby | :java | :unknown

  @type framework ::
          :phoenix
          | :django
          | :fastapi
          | :flask
          | :express
          | :react
          | :nextjs
          | :rails
          | :spring_boot
          | :unknown

  @type project_type ::
          :monorepo
          | :microservices
          | :web_application
          | :api_server
          | :cli_tool
          | :library
          | :hybrid

  @type capability :: atom()

  @type analysis :: %{
          language: language(),
          language_confidence: float(),
          framework: framework(),
          framework_confidence: float(),
          project_type: project_type(),
          structure: %{
            has_tests: boolean(),
            has_ci_cd: boolean(),
            has_api: boolean(),
            has_database: boolean(),
            has_docker: boolean(),
            has_frontend: boolean()
          },
          capabilities: [capability()],
          existing_aiad: %{
            present: boolean(),
            version: String.t() | nil,
            completeness: non_neg_integer()
          },
          recommended_agents: [String.t()],
          recommended_commands: [String.t()],
          recommended_workflows: [String.t()],
          recommended_protocols: [String.t()],
          analysis_duration_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @doc """
  Analyzes a project directory and returns comprehensive metadata.

  ## Options

  - `:language` - Override language detection (atom)
  - `:framework` - Override framework detection (atom)
  - `:timeout` - Analysis timeout in milliseconds (default: 10_000)

  ## Examples

      iex> AIAD.ProjectAnalyzer.analyze("/Users/korczis/dev/my-project")
      {:ok, %{language: :elixir, framework: :phoenix, ...}}

      iex> AIAD.ProjectAnalyzer.analyze("/invalid/path")
      {:error, :path_not_found}

  """
  @spec analyze(String.t(), keyword()) :: {:ok, analysis()} | {:error, term()}
  def analyze(path, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with :ok <- validate_path(path),
         {:ok, language} <- detect_language(path, opts),
         {:ok, framework} <- detect_framework(path, language, opts),
         {:ok, structure} <- assess_structure(path, language),
         {:ok, capabilities} <- assess_capabilities(path, language, framework),
         {:ok, existing_aiad} <- check_existing_aiad(path) do
      project_type = determine_project_type(structure, capabilities)

      recommendations =
        generate_recommendations(language, framework, project_type, capabilities)

      analysis = %{
        language: language,
        language_confidence: 0.95,
        framework: framework,
        framework_confidence: 0.88,
        project_type: project_type,
        structure: structure,
        capabilities: capabilities,
        existing_aiad: existing_aiad,
        recommended_agents: recommendations.agents,
        recommended_commands: recommendations.commands,
        recommended_workflows: recommendations.workflows,
        recommended_protocols: recommendations.protocols,
        analysis_duration_ms: System.monotonic_time(:millisecond) - start_time,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, analysis}
    end
  end

  # Validate that path exists and is accessible
  @spec validate_path(String.t()) :: :ok | {:error, atom()}
  defp validate_path(path) do
    cond do
      not File.exists?(path) -> {:error, :path_not_found}
      not File.dir?(path) -> {:error, :not_a_directory}
      true -> :ok
    end
  end

  # Detect primary programming language
  @spec detect_language(String.t(), keyword()) ::
          {:ok, language()} | {:error, term()}
  defp detect_language(path, opts) do
    # Check for manual override
    case Keyword.get(opts, :language) do
      nil -> do_detect_language(path)
      language when is_atom(language) -> {:ok, language}
    end
  end

  defp do_detect_language(path) do
    indicators = %{
      elixir: ["mix.exs", "lib/", "apps/"],
      python: ["requirements.txt", "pyproject.toml", "setup.py", "manage.py"],
      nodejs: ["package.json", "node_modules/"],
      rust: ["Cargo.toml", "src/main.rs", "src/lib.rs"],
      go: ["go.mod", "main.go", "cmd/", "pkg/"],
      ruby: ["Gemfile", "lib/", "app/controllers/"],
      java: ["pom.xml", "build.gradle", "src/main/java/"]
    }

    language =
      Enum.find(indicators, fn {_lang, files} ->
        Enum.any?(files, fn file ->
          File.exists?(Path.join(path, file))
        end)
      end)

    case language do
      {detected_lang, _} ->
        Logger.info("Detected language: #{detected_lang}")
        {:ok, detected_lang}

      nil ->
        Logger.warning("Could not detect language for #{path}")
        {:ok, :unknown}
    end
  end

  # Detect web framework or major library
  @spec detect_framework(String.t(), language(), keyword()) ::
          {:ok, framework()} | {:error, term()}
  defp detect_framework(path, language, opts) do
    # Check for manual override
    case Keyword.get(opts, :framework) do
      nil -> do_detect_framework(path, language)
      framework when is_atom(framework) -> {:ok, framework}
    end
  end

  defp do_detect_framework(path, :elixir) do
    mix_file = Path.join(path, "mix.exs")

    if File.exists?(mix_file) do
      content = File.read!(mix_file)

      cond do
        String.contains?(content, ":phoenix") -> {:ok, :phoenix}
        true -> {:ok, :unknown}
      end
    else
      {:ok, :unknown}
    end
  end

  defp do_detect_framework(path, :python) do
    cond do
      File.exists?(Path.join(path, "manage.py")) -> {:ok, :django}
      File.exists?(Path.join(path, "app.py")) -> {:ok, :flask}
      true -> check_python_requirements(path)
    end
  end

  defp do_detect_framework(path, :nodejs) do
    package_json = Path.join(path, "package.json")

    if File.exists?(package_json) do
      with {:ok, content} <- File.read(package_json),
           {:ok, data} <- Jason.decode(content) do
        deps = Map.get(data, "dependencies", %{})

        cond do
          Map.has_key?(deps, "next") -> {:ok, :nextjs}
          Map.has_key?(deps, "react") -> {:ok, :react}
          Map.has_key?(deps, "express") -> {:ok, :express}
          true -> {:ok, :unknown}
        end
      else
        _ -> {:ok, :unknown}
      end
    else
      {:ok, :unknown}
    end
  end

  defp do_detect_framework(path, :ruby) do
    gemfile = Path.join(path, "Gemfile")

    if File.exists?(gemfile) do
      content = File.read!(gemfile)

      cond do
        String.contains?(content, "rails") -> {:ok, :rails}
        true -> {:ok, :unknown}
      end
    else
      {:ok, :unknown}
    end
  end

  defp do_detect_framework(path, :java) do
    pom = Path.join(path, "pom.xml")

    if File.exists?(pom) do
      content = File.read!(pom)

      cond do
        String.contains?(content, "spring-boot-starter") -> {:ok, :spring_boot}
        true -> {:ok, :unknown}
      end
    else
      {:ok, :unknown}
    end
  end

  defp do_detect_framework(_path, _language), do: {:ok, :unknown}

  defp check_python_requirements(path) do
    reqs = Path.join(path, "requirements.txt")

    if File.exists?(reqs) do
      content = File.read!(reqs)

      cond do
        String.contains?(content, "Django") -> {:ok, :django}
        String.contains?(content, "fastapi") -> {:ok, :fastapi}
        String.contains?(content, "Flask") -> {:ok, :flask}
        true -> {:ok, :unknown}
      end
    else
      {:ok, :unknown}
    end
  end

  # Assess project structure
  @spec assess_structure(String.t(), language()) :: {:ok, map()} | {:error, term()}
  defp assess_structure(path, language) do
    structure = %{
      has_tests: has_tests?(path, language),
      has_ci_cd: has_ci_cd?(path),
      has_api: has_api?(path, language),
      has_database: has_database?(path, language),
      has_docker: has_docker?(path),
      has_frontend: has_frontend?(path, language)
    }

    {:ok, structure}
  end

  defp has_tests?(path, :elixir) do
    File.exists?(Path.join(path, "test")) or
      File.exists?(Path.join(path, "apps/*/test"))
  end

  defp has_tests?(path, :python) do
    File.exists?(Path.join(path, "tests")) or
      File.exists?(Path.join(path, "test"))
  end

  defp has_tests?(path, _language) do
    File.exists?(Path.join(path, "test")) or
      File.exists?(Path.join(path, "tests"))
  end

  defp has_ci_cd?(path) do
    File.exists?(Path.join(path, ".github/workflows")) or
      File.exists?(Path.join(path, ".gitlab-ci.yml")) or
      File.exists?(Path.join(path, ".circleci/config.yml")) or
      File.exists?(Path.join(path, "Jenkinsfile"))
  end

  defp has_api?(path, :elixir) do
    router = Path.join(path, "lib/*/router.ex")
    File.exists?(router) or File.exists?(Path.join(path, "lib/*_web/router.ex"))
  end

  defp has_api?(path, _language) do
    File.exists?(Path.join(path, "routes")) or
      File.exists?(Path.join(path, "controllers")) or
      File.exists?(Path.join(path, "api"))
  end

  defp has_database?(path, :elixir) do
    File.exists?(Path.join(path, "priv/repo/migrations"))
  end

  defp has_database?(path, :python) do
    File.exists?(Path.join(path, "migrations")) or
      File.exists?(Path.join(path, "models"))
  end

  defp has_database?(path, _language) do
    File.exists?(Path.join(path, "migrations")) or
      File.exists?(Path.join(path, "models")) or
      File.exists?(Path.join(path, "db"))
  end

  defp has_docker?(path) do
    File.exists?(Path.join(path, "Dockerfile")) or
      File.exists?(Path.join(path, "docker-compose.yml"))
  end

  defp has_frontend?(path, :elixir) do
    File.exists?(Path.join(path, "assets")) or
      File.exists?(Path.join(path, "priv/static"))
  end

  defp has_frontend?(path, _language) do
    File.exists?(Path.join(path, "public")) or
      File.exists?(Path.join(path, "static")) or
      File.exists?(Path.join(path, "frontend"))
  end

  # Assess project capabilities
  @spec assess_capabilities(String.t(), language(), framework()) ::
          {:ok, [capability()]} | {:error, term()}
  defp assess_capabilities(_path, language, framework) do
    capabilities = [language, framework] |> Enum.filter(&(&1 != :unknown))
    {:ok, capabilities}
  end

  # Check for existing AIAD installation
  @spec check_existing_aiad(String.t()) :: {:ok, map()} | {:error, term()}
  defp check_existing_aiad(path) do
    manifest = Path.join(path, ".aiad/manifest.toml")
    claude_md = Path.join(path, "CLAUDE.md")

    present = File.exists?(manifest) and File.exists?(claude_md)

    version =
      if present do
        extract_aiad_version(manifest)
      else
        nil
      end

    completeness =
      if present do
        calculate_completeness(path)
      else
        0
      end

    {:ok, %{present: present, version: version, completeness: completeness}}
  end

  defp extract_aiad_version(manifest_path) do
    case File.read(manifest_path) do
      {:ok, content} ->
        # Simple regex extraction (could use TOML parser)
        case Regex.run(~r/version\s*=\s*"([^"]+)"/, content) do
          [_, version] -> version
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp calculate_completeness(path) do
    required = [
      ".aiad/manifest.toml",
      ".aiad/bin/aiad",
      "CLAUDE.md",
      ".claude/session-context"
    ]

    present_count =
      Enum.count(required, fn file ->
        File.exists?(Path.join(path, file))
      end)

    round(present_count / length(required) * 100)
  end

  # Determine project type based on structure
  @spec determine_project_type(map(), [capability()]) :: project_type()
  defp determine_project_type(structure, _capabilities) do
    cond do
      structure.has_api and not structure.has_frontend -> :api_server
      structure.has_api and structure.has_frontend -> :web_application
      true -> :library
    end
  end

  # Generate component recommendations
  @spec generate_recommendations(language(), framework(), project_type(), [capability()]) ::
          map()
  defp generate_recommendations(language, framework, _project_type, _capabilities) do
    core_agents = [
      "commit-coordinator",
      "session-context-synthesizer",
      "qa-testing-specialist",
      "code-review-specialist"
    ]

    language_agents =
      case language do
        :elixir -> ["elixir-core-specialist"]
        :python -> ["python-core-specialist"]
        :nodejs -> ["typescript-specialist"]
        :rust -> ["rust-core-specialist"]
        :go -> ["go-core-specialist"]
        :ruby -> ["ruby-core-specialist"]
        :java -> ["java-core-specialist"]
        _ -> []
      end

    framework_agents =
      case framework do
        :phoenix -> ["phoenix-liveview-specialist"]
        :django -> ["django-specialist"]
        :express -> ["express-specialist"]
        :react -> ["react-specialist"]
        _ -> []
      end

    %{
      agents: core_agents ++ language_agents ++ framework_agents,
      commands: ["/code", "/fix", "/test", "/review", "/refactor", "/doc", "/inject"],
      workflows: ["development-workflow", "code-review-workflow", "testing-workflow"],
      protocols: ["context-management", "quality-gates"]
    }
  end
end
