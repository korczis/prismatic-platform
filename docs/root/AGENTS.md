# Agent Rules Standard (AGENTS.md)

This document defines the **agent rules and guidelines** for the Sig project - a Prismatic Phoenix multi-agent LLM system. All agents (human developers and LLM agents) must follow these standards to ensure consistency with the established architecture decisions.

## Architecture Decision Record (ADR) Compliance

This document implements and enforces the following ADRs:

- [`ADR-0001`](../adrs/adr-0001-core-system-instructions.md) — Core System Instructions (non-negotiable rules, no fabrication, Elixir-first approach)
- [`ADR-0002`](../adrs/adr-0002-project-instructions-and-workflow.md) — Project Instructions & Workflow (alpine-climbing methodology)
- [`ADR-0003`](../adrs/adr-0003-traits-vs-modalities.md) — Traits vs Modalities Design
- [`ADR-0004`](../adrs/adr-0004-replay-and-scoring-engine.md) — Replay & Scoring Engine
- [`ADR-0005`](../adrs/adr-0005-llm-client-architecture.md) — LLM Client Architecture

## Project Guidelines

**Development Workflow**: All work must follow the alpine-climbing workflow established in [`ADR-0002`](../adrs/adr-0002-project-instructions-and-workflow.md):

- Small, safe, sequential steps
- Alignment Summary → Report → Implementation → Verification → Reflection
- No code until aligned

**Core Constraints**: All implementations must adhere to [`ADR-0001`](../adrs/adr-0001-core-system-instructions.md):

- No fabrication of external modules (`Prismatic.*`, `Alaigned.*`, `Kuzu.*`, `Meilisearch.*`)
- Elixir-first approach with OTP/LiveView
- Rich @moduledoc for LLM agent compatibility
- Reproducible, self-contained artifacts

**Technical Standards**:

- **MANDATORY**: Always use `mix compile --strict --all --force --warnings-as-errors` for ALL compilation
- **MANDATORY**: Run `mix precommit` before EVERY commit - MUST NOT commit when precommit fails
- **MANDATORY**: `mix precommit` MUST exactly mirror the GitLab CI pipeline (single source of truth)
- **MANDATORY**: ALL Mix tasks MUST use dot notation (e.g., `mix adr.validate` NOT `mix adr validate`)
- **MANDATORY**: One module per file for ALL Mix task subcommands - NO monolithic task modules
- **MANDATORY**: File naming conventions enforced by `mix naming.validate` in precommit pipeline
- Use the already included and available `:req` (`Req`) library for HTTP requests, **avoid** `:httpoison`, `:tesla`, and `:httpc`. Req is included by default and is the preferred HTTP client for Phoenix apps

**Garden (Read-Only Legacy Integration) Guidelines**: Following [`ADR-0008`](../adrs/adr-0008-garden-read-only-legacy-integration.md):

- **Read-Only Policy**: Garden code in `garden/` directory is **NEVER executed in runtime** - exists solely for study and inspiration
- **Zero Runtime Dependencies**: **FORBIDDEN** to import or reference any code from `garden/` in production code
- **Contract-First Adoption**: All feature transfers MUST use behavior/protocol definitions and adapters in `lib/`
- **Quality Equivalence**: Adopted features MUST meet identical standards as native code (tests, docs, typespecs, telemetry)
- **Alpine Methodology**: All garden adoptions follow the same disciplined workflow as new development
- **Full Provenance**: Complete documentation of origin, licensing, and adoption decisions required
- **CI Exclusion**: Garden code MUST be excluded from compilation, testing, and build processes
- **Alphabetical Order**: All garden project listings MUST maintain alphabetical order in documentation

**MANDATORY Garden Documentation Requirements**:

- **Directory Structure**: EVERY garden project MUST have `docs/garden/<project>/README.md` AND `docs/garden/<project>/capability-overview.md`
- **Consistent Headers**: ALL capability overview files MUST use format: `# 🌱 Garden Project Capability Sheet - <PROJECT_NAME>`
- **Hierarchical Navigation**: ALL garden documentation MUST include consistent navigation headers with breadcrumbs and cross-references
- **Strategic Classification**: ALL projects MUST be categorized as Critical Reference, High-Value Specialized, Infrastructure Patterns, or Under Analysis
- **Adoption Recommendations**: MUST use explicit format: Full Adopt, Partial Adopt, Study Only, or Under Analysis
- **Cross-Reference Integrity**: ALL links between garden documents MUST be validated and maintained
- **Provenance Tracking**: ALL adoptions MUST be recorded in `docs/garden/provenance.md` with complete attribution
- **Quality Gates**: ALL garden documentation MUST pass `mix docs.validate --strict` and ADR compliance validation
- **Idempotent Standards**: ALL garden rules MUST produce identical output regardless of LLM/agent used

**MANDATORY Comprehensive Analysis Requirements**:

- **Branch Analysis**: EVERY garden project MUST have complete branch analysis using `docs/garden/templates/branch-analysis.md`
- **Source Code Analysis**: EVERY project MUST have detailed source analysis using `docs/garden/templates/source-analysis.md`
- **Feature Analysis**: EVERY project MUST have comprehensive feature analysis using `docs/garden/templates/feature-analysis.md`
- **Architecture Pattern Extraction**: ALL projects MUST document architectural patterns, design decisions, and integration approaches
- **Technology Stack Assessment**: ALL projects MUST analyze technology choices, dependencies, and infrastructure requirements
- **Quality Assessment**: ALL projects MUST evaluate code quality, test coverage, documentation, and maintainability
- **Security Analysis**: ALL projects MUST assess security measures, vulnerabilities, and compliance requirements
- **Performance Evaluation**: ALL projects MUST analyze performance characteristics, scalability, and optimization opportunities
- **Integration Readiness**: ALL projects MUST evaluate integration complexity, dependency requirements, and adoption effort
- **Risk Assessment**: ALL projects MUST identify technical, business, and legal risks with mitigation strategies
- **Implementation Roadmap**: ALL projects MUST provide phased adoption strategies with timelines and success metrics
- **Comparative Analysis**: ALL projects MUST compare implementations across branches and identify optimal approaches

**Garden Transfer Process**: Analysis → Study → Contract Design → Implementation → Validation → Documentation → Provenance Update

**MANDATORY Analysis Phase**:

1. **Complete Branch Analysis**: Analyze ALL branches using branch-analysis.md template
2. **Comprehensive Source Analysis**: Detailed code examination using source-analysis.md template
3. **Exhaustive Feature Analysis**: Feature-by-feature evaluation using feature-analysis.md template
4. **Architecture Documentation**: Extract and document all architectural patterns and decisions
5. **Technology Assessment**: Evaluate all technology choices and their strategic implications
6. **Quality Evaluation**: Assess code quality, testing, documentation across entire project
7. **Security Review**: Comprehensive security analysis including vulnerability assessment
8. **Performance Analysis**: Evaluate performance characteristics and scalability patterns
9. **Integration Planning**: Assess integration complexity and development effort requirements
10. **Risk Identification**: Comprehensive risk analysis with detailed mitigation strategies
11. **Strategic Classification**: Determine strategic value and adoption priority
12. **Implementation Roadmap**: Create detailed phased adoption plan with success metrics

- **Mandatory Validation**: All garden adoptions MUST pass `mix precommit` and full quality gates
- **Documentation Sync**: Garden changes MUST trigger README synchronization in affected directories
- **Analysis Completeness**: NO garden project may proceed without COMPLETE analysis documentation
- **Analysis Standards**: ALL analysis MUST be comprehensive, detailed, and exhaustive per templates
- **Analysis Consistency**: ALL analysis MUST produce identical results regardless of agent performing analysis

**Documentation Standards**: All contributions must maintain 100% documentation consistency and compliance:

- Run `mix docs.validate --strict` before committing any documentation changes
- Ensure all ADR references are valid and properly cross-linked using `mix adr.validate`
- Maintain semantic versioning consistency across all documentation
- Use conventional commit messages for all documentation changes (docs: description)
- Validate documentation links with `mix docs.validate links` before committing
- Follow ADR template compliance for all Architecture Decision Records
- Ensure TOML frontmatter is valid where required
- Maintain cross-reference integrity between all project documents

**README.md Synchronization Requirements**: **MANDATORY** for all directory structures:

- **Every directory MUST have a README.md file** that serves as the authoritative documentation index
- **Automatic synchronization**: When code changes are made, the corresponding README.md MUST be updated to reflect those changes
- **Bidirectional consistency**: Code ↔ Documentation synchronization is mandatory - no code changes without README updates
- **Cross-reference integrity**: All mentions of README.md, ADRs, or any markdown documentation MUST follow the same synchronization rules
- **Directory-level documentation**: Each directory's README.md must accurately describe its contents, purpose, and relationships
- **Change propagation**: Updates to any component must trigger README updates in all affected directories
- **Documentation-driven development**: README.md files should be updated FIRST, then code implementation follows
- **Validation enforcement**: Use `mix docs.validate --strict` to ensure README synchronization compliance

## Environment and Development Setup

**Environment Management**: All development must use the comprehensive environment system:

- Use direnv for automatic environment variable management
- Create `.envrc.local` from `.envrc.example` for personal configuration
- Never commit secrets - keep all sensitive data in gitignored files
- Run `mix env.check` to validate environment setup
- Use `env_info` to display current configuration

**Development Tools**: Leverage the comprehensive tooling suite:

- `mix version` - Semantic versioning with git integration
- `mix changelog generate` - Automatic changelog from conventional commits
- `mix release.prepare` - End-to-end release preparation
- `mix gitlab` - GitLab API integration (Project ID: 73713761)
- `mix prompts` - Agent-powered development prompts system
- `./scripts/setup-env.sh` - Automated environment setup
- `just` - Unified task runner (see Justfile for all available commands)

**Essential Agent Commands**: All agents MUST use these standardized commands:

- `mix precommit` - **MANDATORY before EVERY commit** - mirrors CI pipeline exactly
- `mix compile --strict --all --force --warnings-as-errors` - **MANDATORY for ALL compilation**
- `mix validate` - **NEW UMBRELLA SYSTEM** - Auto-generated compile-time validation coordination
- `mix validate.adr --strict` - **AUTO-GENERATED** from mix adr.validate (umbrella system)
- `mix validate.naming` - **AUTO-GENERATED** from mix naming.validate (umbrella system)
- `mix validate.docs --strict` - **AUTO-GENERATED** from mix docs.validate (umbrella system)
- `mix adr.validate --strict` - **MANDATORY ADR validation** (dot notation required)
- `mix docs.validate --strict` - **MANDATORY documentation validation** (dot notation required)
- `mix naming.validate` - **MANDATORY file naming validation** (dot notation required)
- `mix version.current` - **Show current version** (dot notation required)
- `just release` - Complete release workflow with validation
- `just deploy` - Manual deployment with safety checks
- `just changelog` - Generate and validate changelog
- `just docs` - Comprehensive documentation validation and generation
- `just test` - Full test suite with performance and integration tests
- `just precommit` - Pre-commit validation and README synchronization check
- `just sync-docs` - Force synchronization of all README.md files with codebase

**Quality Assurance**: Use multi-layered validation:
**Essential Agent Commands**: All agents MUST use these standardized commands:

- `mix precommit` - **MANDATORY before EVERY commit** - comprehensive validation suite
- `mix validate` - **NEW UMBRELLA SYSTEM** - Automagical compile-time validation coordination
- `mix validate.all` - **AUTO-GENERATED** - Comprehensive umbrella validation
- `mix check.quick` - Fast development checks (uses strict compilation)
- `mix check.all` - Comprehensive quality validation (mirrors precommit)
- `mix naming.validate` - **MANDATORY file naming validation** (enforced in precommit)
- `mix prompts.validate` - Prompts system validation

**ZERO TOLERANCE POLICY**: MUST NOT commit anything when `mix precommit` is not passing

**Documentation Quality Assurance**: Mandatory documentation validation:

- `mix docs.validate` - Complete documentation validation
- `mix docs.validate --quick` - Fast validation for development workflow
- `mix docs.validate --strict` - Comprehensive validation with all checks
- `mix docs.validate links` - Link validation with external URL checking
- `mix adr.validate --strict` - ADR compliance and cross-reference validation
- `mix adr.completeness` - ADR completeness scoring and analysis
- `mix adr.cross_ref` - Bidirectional cross-reference validation
- `mix docs.sync --check` - Validate README.md synchronization with codebase
- `mix docs.sync --update` - Force update all README.md files to match code structure
- `mix naming.validate` - **MANDATORY file naming validation** (includes documentation files)
- `just sync-docs` - Comprehensive README synchronization using Justfile automation
- Pre-commit hooks automatically validate documentation changes AND README synchronization

**CRITICAL Mix Task Architecture Requirements**:

- **MANDATORY**: ALL Mix tasks MUST use dot notation exclusively (e.g., `mix adr.validate`)
- **FORBIDDEN**: Space notation is strictly prohibited (e.g., NO `mix adr validate`)
- **MANDATORY**: One module per file for all Mix task subcommands
- **MANDATORY**: File structure: `lib/mix/tasks/namespace/command.ex` → `Mix.Tasks.Namespace.Command`
- **NEW**: Umbrella validation system with compile-time auto-generation
- **MANDATORY**: All validation tasks MUST implement `Mix.Tasks.Validate.Behavior`
- **AUTO-GENERATION**: Umbrella tasks auto-generated (e.g., `mix validate.adr` from `mix adr.validate`)
- **ENFORCEMENT**: Violations result in build failures and blocked commits
- **LLM COMPLIANCE**: All AI-generated code MUST follow these patterns without exception

### Phoenix v1.8 guidelines

- **Always** begin your LiveView templates with `<Layouts.app flash={@flash} ...>` which wraps all inner content
- The `MyAppWeb.Layouts` module is aliased in the `my_app_web.ex` file, so you can use it without needing to alias it again
- Anytime you run into errors with no `current_scope` assign:
  - You failed to follow the Authenticated Routes guidelines, or you failed to pass `current_scope` to `<Layouts.app>`
  - **Always** fix the `current_scope` error by moving your routes to the proper `live_session` and ensure you pass `current_scope` as needed
- Phoenix v1.8 moved the `<.flash_group>` component to the `Layouts` module. You are **forbidden** from calling `<.flash_group>` outside of the `layouts.ex` module
- Out of the box, `core_components.ex` imports an `<.icon name="hero-x-mark" class="w-5 h-5"/>` component for for hero icons. **Always** use the `<.icon>` component for icons, **never** use `Heroicons` modules or similar
- **Always** use the imported `<.input>` component for form inputs from `core_components.ex` when available. `<.input>` is imported and using it will will save steps and prevent errors
- If you override the default input classes (`<.input class="myclass px-2 py-1 rounded-lg">)`) class with your own values, no default classes are inherited, so your custom classes must fully style the input

<!-- usage-rules-start -->
<!-- phoenix:elixir-start -->

## Elixir guidelines

- Elixir lists **do not support index based access via the access syntax**

  **Never do this (invalid)**:

      i = 0
      mylist = ["blue", "green"]
      mylist[i]

  Instead, **always** use `Enum.at`, pattern matching, or `List` for index based list access, ie:

      i = 0
      mylist = ["blue", "green"]
      Enum.at(mylist, i)

- Elixir variables are immutable, but can be rebound, so for block expressions like `if`, `case`, `cond`, etc
  you _must_ bind the result of the expression to a variable if you want to use it and you CANNOT rebind the result inside the expression, ie:

      # INVALID: we are rebinding inside the `if` and the result never gets assigned
      if connected?(socket) do
        socket = assign(socket, :val, val)
      end

      # VALID: we rebind the result of the `if` to a new variable
      socket =
        if connected?(socket) do
          assign(socket, :val, val)
        end

- **Never** nest multiple modules in the same file as it can cause cyclic dependencies and compilation errors
- **Never** use map access syntax (`changeset[:field]`) on structs as they do not implement the Access behaviour by default. For regular structs, you **must** access the fields directly, such as `my_struct.field` or use higher level APIs that are available on the struct if they exist, `Ecto.Changeset.get_field/2` for changesets
- Elixir's standard library has everything necessary for date and time manipulation. Familiarize yourself with the common `Time`, `Date`, `DateTime`, and `Calendar` interfaces by accessing their documentation as necessary. **Never** install additional dependencies unless asked or for date/time parsing (which you can use the `date_time_parser` package)
- Don't use `String.to_atom/1` on user input (memory leak risk)
- Predicate function names should not start with `is_` and should end in a question mark. Names like `is_thing` should be reserved for guards
- Elixir's builtin OTP primitives like `DynamicSupervisor` and `Registry`, require names in the child spec, such as `{DynamicSupervisor, name: MyApp.MyDynamicSup}`, then you can use `DynamicSupervisor.start_child(MyApp.MyDynamicSup, child_spec)`
- Use `Task.async_stream(collection, callback, options)` for concurrent enumeration with back-pressure. The majority of times you will want to pass `timeout: :infinity` as option

## Mix guidelines

- Read the docs and options before using tasks (by using `mix help task_name`)
- To debug test failures, run tests in a specific file with `mix test test/my_test.exs` or run all previously failed tests with `mix test --failed`
- `mix deps.clean --all` is **almost never needed**. **Avoid** using it unless you have good reason
  <!-- phoenix:elixir-end -->
  <!-- phoenix:phoenix-start -->

## Phoenix guidelines

- Remember Phoenix router `scope` blocks include an optional alias which is prefixed for all routes within the scope. **Always** be mindful of this when creating routes within a scope to avoid duplicate module prefixes.

- You **never** need to create your own `alias` for route definitions! The `scope` provides the alias, ie:

      scope "/admin", AppWeb.Admin do
        pipe_through :browser

        live "/users", UserLive, :index
      end

  the UserLive route would point to the `AppWeb.Admin.UserLive` module

- `Phoenix.View` no longer is needed or included with Phoenix, don't use it
  <!-- phoenix:phoenix-end -->
  <!-- phoenix:ecto-start -->

## Ecto Guidelines

- **Always** preload Ecto associations in queries when they'll be accessed in templates, ie a message that needs to reference the `message.user.email`
- Remember `import Ecto.Query` and other supporting modules when you write `seeds.exs`
- `Ecto.Schema` fields always use the `:string` type, even for `:text`, columns, ie: `field :name, :string`
- `Ecto.Changeset.validate_number/2` **DOES NOT SUPPORT the `:allow_nil` option**. By default, Ecto validations only run if a change for the given field exists and the change value is not nil, so such as option is never needed
- You **must** use `Ecto.Changeset.get_field(changeset, :field)` to access changeset fields
- Fields which are set programatically, such as `user_id`, must not be listed in `cast` calls or similar for security purposes. Instead they must be explicitly set when creating the struct
  <!-- phoenix:ecto-end -->
  <!-- phoenix:html-start -->

## Phoenix HTML guidelines

- Phoenix templates **always** use `~H` or .html.heex files (known as HEEx), **never** use `~E`
- **Always** use the imported `Phoenix.Component.form/1` and `Phoenix.Component.inputs_for/1` function to build forms. **Never** use `Phoenix.HTML.form_for` or `Phoenix.HTML.inputs_for` as they are outdated
- When building forms **always** use the already imported `Phoenix.Component.to_form/2` (`assign(socket, form: to_form(...))` and `<.form for={@form} id="msg-form">`), then access those forms in the template via `@form[:field]`
- **Always** add unique DOM IDs to key elements (like forms, buttons, etc) when writing templates, these IDs can later be used in tests (`<.form for={@form} id="product-form">`)
- For "app wide" template imports, you can import/alias into the `my_app_web.ex`'s `html_helpers` block, so they will be available to all LiveViews, LiveComponent's, and all modules that do `use MyAppWeb, :html` (replace "my_app" by the actual app name)

- Elixir supports `if/else` but **does NOT support `if/else if` or `if/elsif`. **Never use `else if` or `elseif` in Elixir**, **always\*\* use `cond` or `case` for multiple conditionals.

  **Never do this (invalid)**:

      <%= if condition do %>
        ...
      <% else if other_condition %>
        ...
      <% end %>

  Instead **always** do this:

      <%= cond do %>
        <% condition -> %>
          ...
        <% condition2 -> %>
          ...
        <% true -> %>
          ...
      <% end %>

- HEEx require special tag annotation if you want to insert literal curly's like `{` or `}`. If you want to show a textual code snippet on the page in a `<pre>` or `<code>` block you _must_ annotate the parent tag with `phx-no-curly-interpolation`:

      <code phx-no-curly-interpolation>
        let obj = {key: "val"}
      </code>

  Within `phx-no-curly-interpolation` annotated tags, you can use `{` and `}` without escaping them, and dynamic Elixir expressions can still be used with `<%= ... %>` syntax

- HEEx class attrs support lists, but you must **always** use list `[...]` syntax. You can use the class list syntax to conditionally add classes, **always do this for multiple class values**:

      <a class={[
        "px-2 text-white",
        @some_flag && "py-5",
        if(@other_condition, do: "border-red-500", else: "border-blue-100"),
        ...
      ]}>Text</a>

  and **always** wrap `if`'s inside `{...}` expressions with parens, like done above (`if(@other_condition, do: "...", else: "...")`)

  and **never** do this, since it's invalid (note the missing `[` and `]`):

      <a class={
        "px-2 text-white",
        @some_flag && "py-5"
      }> ...
      => Raises compile syntax error on invalid HEEx attr syntax

- **Never** use `<% Enum.each %>` or non-for comprehensions for generating template content, instead **always** use `<%= for item <- @collection do %>`
- HEEx HTML comments use `<%!-- comment --%>`. **Always** use the HEEx HTML comment syntax for template comments (`<%!-- comment --%>`)
- HEEx allows interpolation via `{...}` and `<%= ... %>`, but the `<%= %>` **only** works within tag bodies. **Always** use the `{...}` syntax for interpolation within tag attributes, and for interpolation of values within tag bodies. **Always** interpolate block constructs (if, cond, case, for) within tag bodies using `<%= ... %>`.

  **Always** do this:

        <div id={@id}>
          {@my_assign}
          <%= if @some_block_condition do %>
            {@another_assign}
          <% end %>
        </div>

  and **Never** do this – the program will terminate with a syntax error:

        <%!-- THIS IS INVALID NEVER EVER DO THIS --%>
        <div id="<%= @invalid_interpolation %>">
          {if @invalid_block_construct do}
          {end}
        </div>

  <!-- phoenix:html-end -->
  <!-- phoenix:liveview-start -->

## Phoenix LiveView guidelines

- **Never** use the deprecated `live_redirect` and `live_patch` functions, instead **always** use the `<.link navigate={href}>` and `<.link patch={href}>` in templates, and `push_navigate` and `push_patch` functions LiveViews
- **Avoid LiveComponent's** unless you have a strong, specific need for them
- LiveViews should be named like `AppWeb.WeatherLive`, with a `Live` suffix. When you go to add LiveView routes to the router, the default `:browser` scope is **already aliased** with the `AppWeb` module, so you can just do `live "/weather", WeatherLive`
- Remember anytime you use `phx-hook="MyHook"` and that js hook manages its own DOM, you **must** also set the `phx-update="ignore"` attribute
- **Never** write embedded `<script>` tags in HEEx. Instead always write your scripts and hooks in the `assets/js` directory and integrate them with the `assets/js/app.js` file

### LiveView streams

- **Always** use LiveView streams for collections for assigning regular lists to avoid memory ballooning and runtime termination with the following operations:
  - basic append of N items - `stream(socket, :messages, [new_msg])`
  - resetting stream with new items - `stream(socket, :messages, [new_msg], reset: true)` (e.g. for filtering items)
  - prepend to stream - `stream(socket, :messages, [new_msg], at: -1)`
  - deleting items - `stream_delete(socket, :messages, msg)`

- When using the `stream/3` interfaces in the LiveView, the LiveView template must 1) always set `phx-update="stream"` on the parent element, with a DOM id on the parent element like `id="messages"` and 2) consume the `@streams.stream_name` collection and use the id as the DOM id for each child. For a call like `stream(socket, :messages, [new_msg])` in the LiveView, the template would be:

      <div id="messages" phx-update="stream">
        <div :for={{id, msg} <- @streams.messages} id={id}>
          {msg.text}
        </div>
      </div>

- LiveView streams are _not_ enumerable, so you cannot use `Enum.filter/2` or `Enum.reject/2` on them. Instead, if you want to filter, prune, or refresh a list of items on the UI, you **must refetch the data and re-stream the entire stream collection, passing reset: true**:

      def handle_event("filter", %{"filter" => filter}, socket) do
        # re-fetch the messages based on the filter
        messages = list_messages(filter)

        {:noreply,
        socket
        |> assign(:messages_empty?, messages == [])
        # reset the stream with the new messages
        |> stream(:messages, messages, reset: true)}
      end

- LiveView streams _do not support counting or empty states_. If you need to display a count, you must track it using a separate assign. For empty states, you can use Tailwind classes:

      <div id="tasks" phx-update="stream">
        <div class="hidden only:block">No tasks yet</div>
        <div :for={{id, task} <- @stream.tasks} id={id}>
          {task.name}
        </div>
      </div>

  The above only works if the empty state is the only HTML block alongside the stream for-comprehension.

- **Never** use the deprecated `phx-update="append"` or `phx-update="prepend"` for collections

### LiveView tests

- `Phoenix.LiveViewTest` module and `LazyHTML` (included) for making your assertions
- Form tests are driven by `Phoenix.LiveViewTest`'s `render_submit/2` and `render_change/2` functions
- Come up with a step-by-step test plan that splits major test cases into small, isolated files. You may start with simpler tests that verify content exists, gradually add interaction tests
- **Always reference the key element IDs you added in the LiveView templates in your tests** for `Phoenix.LiveViewTest` functions like `element/2`, `has_element/2`, selectors, etc
- **Never** tests again raw HTML, **always** use `element/2`, `has_element/2`, and similar: `assert has_element?(view, "#my-form")`
- Instead of relying on testing text content, which can change, favor testing for the presence of key elements
- Focus on testing outcomes rather than implementation details
- Be aware that `Phoenix.Component` functions like `<.form>` might produce different HTML than expected. Test against the output HTML structure, not your mental model of what you expect it to be
- When facing test failures with element selectors, add debug statements to print the actual HTML, but use `LazyHTML` selectors to limit the output, ie:

      html = render(view)
      document = LazyHTML.from_fragment(html)
      matches = LazyHTML.filter(document, "your-complex-selector")
      IO.inspect(matches, label: "Matches")

### Form handling

#### Creating a form from params

If you want to create a form based on `handle_event` params:

    def handle_event("submitted", params, socket) do
      {:noreply, assign(socket, form: to_form(params))}
    end

When you pass a map to `to_form/1`, it assumes said map contains the form params, which are expected to have string keys.

You can also specify a name to nest the params:

    def handle_event("submitted", %{"user" => user_params}, socket) do
      {:noreply, assign(socket, form: to_form(user_params, as: :user))}
    end

#### Creating a form from changesets

When using changesets, the underlying data, form params, and errors are retrieved from it. The `:as` option is automatically computed too. E.g. if you have a user schema:

    defmodule MyApp.Users.User do
      use Ecto.Schema
      ...
    end

And then you create a changeset that you pass to `to_form`:

    %MyApp.Users.User{}
    |> Ecto.Changeset.change()
    |> to_form()

Once the form is submitted, the params will be available under `%{"user" => user_params}`.

In the template, the form form assign can be passed to the `<.form>` function component:

    <.form for={@form} id="todo-form" phx-change="validate" phx-submit="save">
      <.input field={@form[:field]} type="text" />
    </.form>

Always give the form an explicit, unique DOM ID, like `id="todo-form"`.

#### Avoiding form errors

**Always** use a form assigned via `to_form/2` in the LiveView, and the `<.input>` component in the template. In the template **always access forms this**:

    <%!-- ALWAYS do this (valid) --%>
    <.form for={@form} id="my-form">
      <.input field={@form[:field]} type="text" />
    </.form>

And **never** do this:

    <%!-- NEVER do this (invalid) --%>
    <.form for={@changeset} id="my-form">
      <.input field={@changeset[:field]} type="text" />
    </.form>

- You are FORBIDDEN from accessing the changeset in the template as it will cause errors
- **Never** use `<.form let={f} ...>` in the template, instead **always use `<.form for={@form} ...>`**, then drive all form references from the form assign as in `@form[:field]`. The UI should **always** be driven by a `to_form/2` assigned in the LiveView module that is derived from a changeset
  <!-- phoenix:liveview-end -->
  <!-- usage-rules-end -->

---

## 🔗 Related Documentation

### Core Project Documents

- [README.md](../README.md) - Project overview and quick start guide
- [Project Instructions](PROJECT_INSTRUCTIONS.md) - Detailed workflow and collaboration guidelines
- [System Instructions](SYSTEM_INSTRUCTIONS.md) - Foundational system instructions for all contributors
- [Documentation Standards](DOCUMENTATION_STANDARDS.md) - Unified formatting and cross-referencing standards
- Project Plan (`PLAN.md`, historical — no longer in repo) - Multi-agent coordination and current status

### Architecture Decisions

- [`ADR-0009`](../adrs/adr-0009-mix-task-architecture-dot-notation.md) - **MANDATORY** Mix Task Architecture with dot notation

### Environment and Development

- [Environment Guide](../ENVIRONMENT.md) - Comprehensive environment setup documentation (635+ lines)
- Environment Setup Summary (`ENVIRONMENT_SETUP.md`, historical — no longer in repo) - Implementation overview and quick reference
- Development Tooling (`lib/mix/TOOLING.md`, historical — no longer in repo) - Comprehensive tooling documentation
- Setup Script (`scripts/setup-env.sh`, historical — no longer in repo) - Automated environment setup

### Architecture Decisions

- [`ADR-0001`](../adrs/adr-0001-core-system-instructions.md) - Core System Instructions (foundational)
- [`ADR-0002`](../adrs/adr-0002-project-instructions-and-workflow.md) - Project Instructions & Workflow (alpine methodology)
- [`ADR-0003`](../adrs/adr-0003-traits-vs-modalities.md) - Traits vs Modalities Design
- [`ADR-0004`](../adrs/adr-0004-replay-and-scoring-engine.md) - Replay & Scoring Engine
- [`ADR-0005`](../adrs/adr-0005-llm-client-architecture.md) - LLM Client Architecture
- [`ADR-0009`](../adrs/adr-0009-mix-task-architecture-dot-notation.md) - **CRITICAL** Mix Task Architecture with dot notation (MANDATORY)

### Implementation Documentation

- [Blackboard System](../README.md) - Communication backbone implementation
- [Mix Tasks](../README.md) - Development utilities and comprehensive tooling
- [Changelog](../../CHANGELOG.md) - Generated project changelog with conventional commits

### Quick Reference Commands

```bash
# MANDATORY Commands (MUST use before every commit)
mix precommit                   # **MANDATORY** - Pre-commit validation (mirrors CI)
mix compile --strict --all --force --warnings-as-errors  # **MANDATORY** compilation

# Umbrella Validation System (NEW - Auto-Generated at Compile Time)
mix validate                    # **NEW** - Comprehensive umbrella validation with coordination
mix validate.all               # **NEW** - Explicit comprehensive validation
mix validate.adr               # **AUTO-GENERATED** - From mix adr.validate (behavior contract)
mix validate.naming            # **AUTO-GENERATED** - From mix naming.validate (behavior contract)
mix validate.docs              # **AUTO-GENERATED** - From mix docs.validate (behavior contract)
mix validate.changelog         # **AUTO-GENERATED** - From mix changelog.validate (behavior contract)
mix validate --categories docs,structure  # **NEW** - Filter by validation categories
mix validate --priorities critical,high   # **NEW** - Filter by priority levels
mix validate --format junit --output report.xml # **NEW** - CI/CD integration

# Environment setup
./scripts/setup-env.sh          # Automated setup
mix env.check                   # Validate environment
env_info                        # Show configuration

# Development workflow
mix check.quick                 # Fast development checks (uses strict compilation)
mix check.all                   # Comprehensive validation (mirrors precommit)

# File naming validation (MANDATORY dot notation)
mix naming.validate             # **MANDATORY** - File naming validation
mix naming.validate --fix       # Attempt automatic fixes
mix naming.report               # Generate compliance report
mix naming.validate --staged-only # Validate staged files only (pre-commit)

# Documentation validation and management (MANDATORY dot notation)
mix docs.validate               # Complete documentation validation
mix docs.validate --quick       # Fast documentation validation
mix docs.validate --strict      # Comprehensive documentation validation
mix docs.validate links         # Link validation with external checking
mix docs.validate --ci          # CI-optimized validation
mix docs.validate --staged-only # Validate only staged files (pre-commit)
mix docs.sync --check           # README synchronization check
mix docs.sync --update          # Force README synchronization

# ADR management and validation (MANDATORY dot notation)
mix adr.validate                # ADR compliance validation
mix adr.validate --strict       # Strict ADR validation
mix adr.completeness            # ADR completeness analysis
mix adr.cross_ref               # Cross-reference validation
mix adr.create "Title"          # Create new ADR from template
mix adr.list                    # List all ADRs

# Version and release management (MANDATORY dot notation)
mix version.current             # Show current version
mix version.bump patch          # Bump version
mix version.check               # Version consistency check
mix changelog.generate          # Generate changelog
mix release.prepare patch       # Prepare release

# GitLab integration (MANDATORY dot notation)
mix gitlab.info                 # Project information
mix gitlab.release              # Release management

# Agent-powered development (MANDATORY dot notation)
mix prompts.list                # List available prompts
mix prompts.compose <template>  # Compose prompt from template
mix prompts.generate <type>     # Generate context-aware prompt
mix prompts.validate            # Validate prompts system

# Development utilities (MANDATORY dot notation)
mix dev.setup                   # Development environment setup
mix health.check                # Application health check

# Pre-commit hooks installation
./scripts/install-precommit-hooks.sh    # Install comprehensive pre-commit validation

# CRITICAL: ALL commands above use MANDATORY dot notation
# FORBIDDEN: Space notation (e.g., "mix adr validate") will cause build failures
```

---

## 🎯 Agent-Powered Development Integration

### Prompts System Integration

The project includes a comprehensive **prompts system** that provides sophisticated prompt templates and composition tools for agent-powered development workflows:

- **[Prompts System Documentation](../README.md)** - Complete prompts system architecture and usage
- **Template-Based Composition** - EEx-powered prompt templates with context awareness
- **Agent-Specific Prompts** - Specialized prompts for different agent roles and capabilities
- **Quality Assurance Integration** - Prompt validation and consistency checking
- **Multi-Agent Coordination** - Prompts designed for seamless agent collaboration

**Available Prompt Categories:**

- `prompts/development/` - Feature development, bug fixing, refactoring workflows
- `prompts/architecture/` - ADR creation, system design, integration patterns
- `prompts/agents/` - Agent-specific roles and capabilities
- `prompts/quality/` - Code review, security analysis, testing strategies
- `prompts/cognitive/` - Cognitive architecture specific prompts

**Usage Examples:**

```bash
# List all available prompts by category
mix prompts

# Search for specific prompt types
mix prompts.search architecture

# Compose a feature development prompt with context
mix prompts.compose development/feature_development

# Generate context-aware debugging prompt
mix prompts.generate debug --context current_issue.json

# Validate all prompts for consistency
mix prompts.validate
```

---

## 📋 Documentation Compliance Requirements

### Mandatory Documentation Validation

All agents **MUST** ensure 100% documentation consistency and compliance through:

**Pre-Commit Validation**:

- Install comprehensive pre-commit hooks: `./scripts/install-precommit-hooks.sh`
- Hooks automatically validate documentation changes, ADR compliance, and link integrity
- All documentation changes require validation before commit acceptance

**Continuous Integration**:

- CI/CD pipeline automatically validates documentation consistency
- ADR compliance checking integrated into merge request validation
- External link validation ensures documentation accuracy
- Semantic commit message validation enforces conventional commit standards

**Quality Gates**:

- Documentation validation is a **non-negotiable** requirement for all PRs
- ADR cross-reference validation prevents broken architectural documentation
- Link validation ensures no broken internal or external references
- Format validation maintains consistent documentation structure

**Manual Validation Commands**:

```bash
# Before any documentation commit
mix docs.validate --strict
mix adr.validate --strict
mix adr.cross_ref

# For pre-commit validation
mix docs.validate --staged-only
mix adr.precommit --staged-only

# For CI/CD integration
mix docs.validate --ci --format junit --output docs-report.xml
mix adr.ci.validate --format junit --output adr-report.xml
```

### Documentation Standards Enforcement

**Architecture Decision Records (ADRs)**:

- All ADRs must follow the established template structure
- Required sections: Summary, Context, Decision, Consequences
- Metadata section mandatory with tags, versions, impact level
- Cross-references must be bidirectional and validated
- Status updates require proper ADR lifecycle management
- **Command specifications**: All ADRs MUST include standardized commands that agents must implement and use
- **Justfile integration**: ADR-mandated commands must be integrated into the unified Justfile system
- **README synchronization**: ADR changes must trigger README updates in affected directories

**Justfile Integration Requirements** (as mandated by ADR system):

- **Single source of truth**: All development tasks wrapped in mix tasks with Justfile providing unified interface
- **Compile-time generation**: Advanced compile-time generation ensures Justfile stays synchronized with all tooling
- **Comprehensive coverage**: Release management, deployment, changelog generation, documentation validation, testing
- **Agent compatibility**: All commands designed for both human and LLM agent execution
- **Safety checks**: Built-in validation and rollback capabilities for critical operations
- **Documentation sync**: Justfile commands automatically maintain README.md synchronization

**Cross-Reference Integrity**:

- All document references must be valid and reachable
- ADR references must use consistent `ADR-NNNN` link format, e.g. [`ADR-0009`](../adrs/adr-0009-mix-task-architecture-dot-notation.md)
- Version numbers must be consistent across all documentation
- Project references must use correct GitLab Project ID: 73713761

**Link Validation**:

- Internal links validated for file existence and path correctness
- External links validated for reachability (with appropriate timeouts)
- Anchor links validated for target existence
- Broken link detection integrated into CI/CD pipeline

---

_This document ensures all agents (human and LLM) follow consistent development standards aligned with the Sig project's architectural decisions, comprehensive tooling, agent-powered development workflows, alpine-climbing methodology, **mandatory 100% documentation compliance**, **CRITICAL Mix task dot notation requirements**, and **REVOLUTIONARY umbrella validation system with compile-time auto-generation**._

## 🚨 CRITICAL Mix Task Requirements

**NON-NEGOTIABLE**: All Mix tasks MUST follow these patterns:

### 🎯 NEW: Umbrella Validation System (Auto-Generated)

```bash
# Umbrella System - Compile-Time Generated from Validation Tasks
mix validate                    # Comprehensive umbrella validation with coordination
mix validate.all               # Explicit comprehensive validation
mix validate.adr --strict      # Auto-generated from mix adr.validate
mix validate.naming --fix      # Auto-generated from mix naming.validate
mix validate.docs --links      # Auto-generated from mix docs.validate
mix validate.changelog         # Auto-generated from mix changelog.validate

# Advanced Umbrella Features
mix validate --categories documentation,structure  # Filter by categories
mix validate --priorities critical,high           # Filter by priority
mix validate --parallel false --fail-fast         # Sequential with fail-fast
mix validate --format junit --output report.xml   # CI/CD integration
```

### Correct Dot Notation (MANDATORY)

```bash
# ADR Management
mix adr.validate --strict
mix adr.create "Title"
mix adr.list

# Documentation
mix docs.validate --strict
mix docs.sync --check

# File Naming
mix naming.validate
mix naming.fix
mix naming.report

# Version Management
mix version.current
mix version.bump patch

# All other tasks follow same pattern
```

### Forbidden Space Notation (WILL CAUSE BUILD FAILURES)

```bash
# NEVER USE THESE - BUILD WILL FAIL
mix adr validate        # ❌ FORBIDDEN - Use mix adr.validate or mix validate.adr
mix docs validate       # ❌ FORBIDDEN - Use mix docs.validate or mix validate.docs
mix naming validate     # ❌ FORBIDDEN - Use mix naming.validate or mix validate.naming
mix version current     # ❌ FORBIDDEN - Use mix version.current
mix validate all        # ❌ FORBIDDEN - Use mix validate.all (dot notation required)
```

### 🏗️ Umbrella System Architecture

**Behavior Contracts**: All validation tasks MUST implement `Mix.Tasks.Validate.Behavior`
**Protocol Support**: Polymorphic validation via `Mix.Tasks.Validate.Protocol`  
**Compile-Time Generation**: Zero runtime overhead with macro-based discovery
**Test Enforcement**: Comprehensive test suite validates behavior compliance
**CI/CD Integration**: Built-in support for multiple output formats

**Enforcement**: Violations result in immediate build failures and blocked commits. This is enforced at precommit, CI/CD, and documentation validation levels.

**Project Status**: Production-ready with comprehensive tooling, agent-powered development, automated documentation validation, and **REVOLUTIONARY umbrella validation system**
**GitLab Project ID**: 73713761
**Current Version**: 0.2.1
**Prompts System**: Integrated with 25+ specialized templates
**Documentation Compliance**: 100% validation enforced through CI/CD and pre-commit hooks
**Umbrella System**: ✅ COMPLETE - Compile-time auto-generation with behavior contracts
**Last Updated**: December 19, 2024

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
