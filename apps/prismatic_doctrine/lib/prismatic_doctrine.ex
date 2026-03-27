defmodule PrismaticDoctrine do
  @moduledoc """
  Compile-time doctrine compliance enforcement.

  Provides a `use` macro that validates module compliance with
  Prismatic Platform doctrines at compile time.

  ## Usage

      defmodule MyApp.Feature do
        use PrismaticDoctrine, pillars: [:docs, :zero]

        @moduledoc \"\"\"
        My feature module.
        \"\"\"

        @doc "Does something."
        @spec do_something(term()) :: :ok
        def do_something(_input), do: :ok
      end

  ## Pillars

  - `:docs` - Validates @moduledoc, @doc, @spec on public functions
  - `:zero` - Detects banned runtime patterns (String.to_atom, bare rescue)
  - `:perf` - Detects performance anti-patterns (length == 0, N+1)
  - `:seal` - Detects security anti-patterns (SQL injection, code eval)

  Violations emit compiler warnings (not errors), so development is not blocked.
  Use `mix compile --warnings-as-errors` in CI to enforce.
  """

  defmacro __using__(opts) do
    pillars = Keyword.get(opts, :pillars, [:docs])

    quote do
      @_prismatic_doctrine_pillars unquote(pillars)
      @after_compile {PrismaticDoctrine.Compiler, :validate}
    end
  end
end
