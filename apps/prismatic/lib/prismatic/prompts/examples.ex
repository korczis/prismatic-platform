defmodule Prismatic.Prompts.Examples do
  @moduledoc """
  Example prompts demonstrating the Prismatic Prompts DSL.

  This module contains reference implementations showing various features:
  - Simple prompts with parameters
  - Complex prompts with constraints
  - Prompts with multiple parameter types
  - Fragment composition
  - Metadata and versioning
  """

  use Prismatic.Prompts.DSL

  @doc """
  Simple greeting prompt with required parameter.

  ## Parameters

  - `name` (required) - Name of person to greet

  ## Example

      iex> {:ok, prompt} = Prismatic.Prompts.Examples.get_prompt(:hello_world)
      iex> Prismatic.Prompts.DSL.render(prompt, %{"name" => "Alice"})
      {:ok, "Hello Alice! How are you today?"}

  """
  defprompt :hello_world,
    title: "Hello World",
    description: "A simple greeting prompt",
    tags: ["greeting", "example", "simple"],
    version: "1.0.0",
    params: [
      name: [type: :string, required: true, description: "Name of person to greet"]
    ] do
    """
    Hello {{name}}! How are you today?
    """
  end

  @doc """
  Code review assistant with language and focus parameters.

  ## Parameters

  - `code` (required) - Code to review
  - `language` (required) - Programming language
  - `focus` - Review focus area (security, performance, style, or all)

  ## Example

      iex> {:ok, prompt} = Prismatic.Prompts.Examples.get_prompt(:code_review)
      iex> params = %{
      ...>   "code" => "def hello(name):\\n  print(f'Hello {name}')",
      ...>   "language" => "Python",
      ...>   "focus" => "style"
      ...> }
      iex> {:ok, rendered} = Prismatic.Prompts.DSL.render(prompt, params)
      iex> rendered =~ "Python"
      true

  """
  defprompt :code_review,
    title: "Code Review Assistant",
    description: "Reviews code for security, performance, and style issues",
    tags: ["development", "review", "analysis"],
    version: "1.0.0",
    audience: ["developers", "code-reviewers"],
    status: :published,
    params: [
      code: [
        type: :string,
        required: true,
        description: "Source code to review"
      ],
      language: [
        type: :string,
        required: true,
        description: "Programming language (e.g., Python, JavaScript, Elixir)"
      ],
      focus: [
        type: :enum,
        enum_values: ["security", "performance", "style", "all"],
        default: "all",
        description: "Aspect to focus on during review"
      ]
    ] do
    """
    You are an expert code reviewer. Review the following {{language}} code:

    ```{{language}}
    {{code}}
    ```

    Focus on: {{focus}}

    Provide:
    1. Overall assessment
    2. Specific issues found
    3. Recommendations for improvement
    4. Code quality score (1-10)
    """
  end

  @doc """
  SQL query generator with schema and requirements.

  ## Parameters

  - `schema` (required) - Database schema description
  - `requirement` (required) - Natural language query requirement
  - `dialect` - SQL dialect (postgresql, mysql, sqlite)
  - `optimize` - Whether to optimize for performance

  """
  defprompt :sql_generator,
    title: "SQL Query Generator",
    description: "Generates SQL queries from natural language requirements",
    tags: ["database", "sql", "generation"],
    version: "1.1.0",
    params: [
      schema: [
        type: :string,
        required: true,
        description: "Database schema (tables, columns, relationships)"
      ],
      requirement: [
        type: :string,
        required: true,
        description: "Natural language description of desired query"
      ],
      dialect: [
        type: :enum,
        enum_values: ["postgresql", "mysql", "sqlite", "sqlserver"],
        default: "postgresql",
        description: "SQL dialect to generate"
      ],
      optimize: [
        type: :boolean,
        default: true,
        description: "Include performance optimizations"
      ]
    ] do
    """
    Given this database schema:

    {{schema}}

    Generate a {{dialect}} SQL query that: {{requirement}}

    Requirements:
    - Use proper table and column names from schema
    - Include appropriate JOIN clauses
    - Add WHERE conditions as needed
    {{#if optimize}}- Optimize with indexes and query structure{{/if}}
    - Include helpful comments

    Provide:
    1. The SQL query
    2. Explanation of the query logic
    3. Expected result structure
    {{#if optimize}}4. Performance considerations{{/if}}
    """
  end

  @doc """
  Bug report analyzer with severity classification.

  ## Parameters

  - `bug_report` (required) - Bug report text
  - `context` - Additional context (logs, stack traces)
  - `priority` - Bug priority level

  """
  defprompt :bug_analyzer,
    title: "Bug Report Analyzer",
    description: "Analyzes bug reports and provides triage recommendations",
    tags: ["debugging", "triage", "analysis"],
    version: "1.0.0",
    params: [
      bug_report: [
        type: :string,
        required: true,
        description: "Bug report description"
      ],
      context: [
        type: :string,
        default: "",
        description: "Additional context (logs, stack traces, environment)"
      ],
      priority: [
        type: :enum,
        enum_values: ["critical", "high", "medium", "low"],
        default: "medium",
        description: "Reported priority level"
      ]
    ] do
    """
    Analyze this bug report:

    {{bug_report}}

    {{#if context}}
    Additional Context:
    {{context}}
    {{/if}}

    Reported Priority: {{priority}}

    Provide:
    1. Bug severity assessment (critical/high/medium/low)
    2. Root cause hypothesis
    3. Affected components/systems
    4. Reproduction steps (if determinable)
    5. Suggested investigation approach
    6. Estimated complexity to fix
    7. Recommended priority (with justification if different from reported)
    """
  end

  @doc """
  API documentation generator.

  ## Parameters

  - `function_signature` (required) - Function signature
  - `implementation` - Function implementation code
  - `style` - Documentation style guide

  """
  defprompt :api_docs,
    title: "API Documentation Generator",
    description: "Generates comprehensive API documentation from code",
    tags: ["documentation", "api", "generation"],
    version: "1.0.0",
    params: [
      function_signature: [
        type: :string,
        required: true,
        description: "Function signature with type annotations"
      ],
      implementation: [
        type: :string,
        default: "",
        description: "Function implementation (helps infer behavior)"
      ],
      style: [
        type: :enum,
        enum_values: ["minimal", "standard", "comprehensive"],
        default: "standard",
        description: "Documentation detail level"
      ]
    ] do
    """
    Generate API documentation for:

    {{function_signature}}

    {{#if implementation}}
    Implementation:
    ```
    {{implementation}}
    ```
    {{/if}}

    Style: {{style}}

    Include:
    1. Brief description (one line)
    {{#if style == "comprehensive"}}2. Detailed description{{/if}}
    3. Parameters (with types and descriptions)
    4. Return value (type and description)
    5. Usage examples ({{#if style == "minimal"}}1{{else if style == "standard"}}2{{else}}3{{/if}})
    {{#if style == "comprehensive"}}6. Error conditions
    7. Performance considerations
    8. Related functions{{/if}}
    """
  end

  @doc """
  Commit message generator.

  ## Parameters

  - `diff` (required) - Git diff output
  - `convention` - Commit message convention
  - `scope` - Change scope/component

  """
  defprompt :commit_message,
    title: "Commit Message Generator",
    description: "Generates conventional commit messages from git diffs",
    tags: ["git", "commits", "generation"],
    version: "1.0.0",
    params: [
      diff: [
        type: :string,
        required: true,
        description: "Git diff output"
      ],
      convention: [
        type: :enum,
        enum_values: ["conventional", "angular", "atom", "custom"],
        default: "conventional",
        description: "Commit message format convention"
      ],
      scope: [
        type: :string,
        default: "",
        description: "Scope of changes (component/module name)"
      ]
    ] do
    """
    Analyze this git diff and generate a {{convention}} commit message:

    {{diff}}

    {{#if scope}}Scope: {{scope}}{{/if}}

    Generate:
    1. Commit message title (max 50 chars)
    2. Commit message body (wrapped at 72 chars)
    3. Breaking changes section (if applicable)

    Follow {{convention}} commit format:
    - Use appropriate type (feat, fix, docs, style, refactor, test, chore)
    - Include scope if provided
    - Write clear, imperative mood descriptions
    - List key changes in body
    """
  end
end
