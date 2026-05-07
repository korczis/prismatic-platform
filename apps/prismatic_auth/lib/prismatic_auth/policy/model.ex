# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticAuth.Policy.Model do
  @moduledoc """
  PERM Model Parser for authorization configuration.

  ## Absorption Origin

  Absorbed from casbin-ex model parsing patterns. The PERM model defines:
  - **P**olicy definition (permissions)
  - **E**ffect (allow/deny aggregation)
  - **R**equest definition (what we're checking)
  - **M**atcher (boolean expression)

  ## Model Format

      [request_definition]
      r = sub, obj, act

      [policy_definition]
      p = sub, obj, act
      p2 = sub, act

      [role_definition]
      g = _, _
      g2 = _, _, _

      [policy_effect]
      e = some(where (p.eft == allow))

      [matchers]
      m = g(r.sub, p.sub) && r.obj == p.obj && r.act == p.act

  """

  @type section :: :request_definition | :policy_definition | :role_definition | :policy_effect | :matchers
  @type model :: %{
          request_definition: map(),
          policy_definition: map(),
          role_definition: map(),
          policy_effect: String.t(),
          matchers: String.t()
        }

  defstruct request_definition: %{},
            policy_definition: %{},
            role_definition: %{},
            policy_effect: "some(where (p.eft == allow))",
            matchers: ""

  # Allowlist of all known Casbin PERM model tokens.
  # Maps string representations to atoms. Using an explicit allowlist
  # avoids String.to_atom (atom table exhaustion) and
  # String.to_existing_atom (crashes when atom not yet interned).
  @known_casbin_atoms %{
    # Section headers
    "request_definition" => :request_definition,
    "policy_definition" => :policy_definition,
    "role_definition" => :role_definition,
    "policy_effect" => :policy_effect,
    "matchers" => :matchers,
    # Definition keys (r=request, p=policy, g=role group, e=effect, m=matcher)
    "r" => :r,
    "r2" => :r2,
    "p" => :p,
    "p2" => :p2,
    "p3" => :p3,
    "g" => :g,
    "g2" => :g2,
    "g3" => :g3,
    "e" => :e,
    "m" => :m,
    # Standard PERM attributes
    "sub" => :sub,
    "obj" => :obj,
    "act" => :act,
    "eft" => :eft,
    "dom" => :dom,
    # Extended attributes
    "sub_rule" => :sub_rule,
    "obj_rule" => :obj_rule,
    "act_rule" => :act_rule,
    # Wildcard placeholder used in role definitions
    "_" => :_
  }

  @doc """
  Parse a model configuration string into a structured model.

  ## Examples

      iex> conf = \"\"\"
      ...> [request_definition]
      ...> r = sub, obj, act
      ...>
      ...> [policy_definition]
      ...> p = sub, obj, act
      ...>
      ...> [matchers]
      ...> m = r.sub == p.sub && r.obj == p.obj && r.act == p.act
      ...> \"\"\"
      iex> {:ok, model} = PrismaticAuth.Policy.Model.parse(conf)
      iex> model.request_definition
      %{r: [:sub, :obj, :act]}

  """
  @spec parse(String.t()) :: {:ok, model()} | {:error, term()}
  def parse(config) when is_binary(config) do
    config
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "#")))
    |> parse_sections()
    |> validate_model()
  end

  @doc """
  Parse a model configuration from a file.

  ## Examples

      iex> # Tested via integration tests
      iex> :ok
      :ok

  """
  @spec parse_file(Path.t()) :: {:ok, model()} | {:error, term()}
  def parse_file(path) do
    case File.read(path) do
      {:ok, content} -> parse(content)
      {:error, reason} -> {:error, {:file_error, reason}}
    end
  end

  @doc """
  Get the attributes for a request/policy definition.

  ## Examples

      iex> model = %Model{request_definition: %{r: [:sub, :obj, :act]}}
      iex> Model.get_attributes(model, :request_definition, :r)
      [:sub, :obj, :act]

  """
  @spec get_attributes(model(), section(), atom()) :: [atom()]
  def get_attributes(model, section, key) do
    model
    |> Map.get(section, %{})
    |> Map.get(key, [])
  end

  @doc """
  Check if a model has a role definition.

  ## Examples

      iex> model = %PrismaticAuth.Policy.Model{role_definition: %{}}
      iex> PrismaticAuth.Policy.Model.has_role_definition?(model)
      false

  """
  @spec has_role_definition?(model()) :: boolean()
  def has_role_definition?(model) do
    map_size(model.role_definition) > 0
  end

  # ============================================================================
  # Parsing Functions
  # ============================================================================

  defp parse_sections(lines) do
    parse_sections(lines, nil, %__MODULE__{})
  end

  defp parse_sections([], _current_section, model), do: model

  defp parse_sections([line | rest], current_section, model) do
    cond do
      section_header?(line) ->
        section = parse_section_header(line)
        parse_sections(rest, section, model)

      current_section != nil and String.contains?(line, "=") ->
        model = parse_definition(line, current_section, model)
        parse_sections(rest, current_section, model)

      true ->
        parse_sections(rest, current_section, model)
    end
  end

  defp section_header?(line) do
    String.starts_with?(line, "[") and String.ends_with?(line, "]")
  end

  defp parse_section_header(line) do
    key =
      line
      |> String.trim_leading("[")
      |> String.trim_trailing("]")

    Map.get(@known_casbin_atoms, key, :unknown)
  end

  defp parse_definition(line, section, model)
       when section in [:request_definition, :policy_definition, :role_definition] do
    case String.split(line, "=", parts: 2) do
      [key, value] ->
        trimmed = String.trim(key)

        case Map.fetch(@known_casbin_atoms, trimmed) do
          {:ok, atom_key} ->
            attrs = parse_attributes(value)
            update_in(model, [Access.key!(section)], &Map.put(&1, atom_key, attrs))

          :error ->
            model
        end

      _ ->
        model
    end
  end

  defp parse_definition(line, :policy_effect, model) do
    case String.split(line, "=", parts: 2) do
      [_key, value] ->
        %{model | policy_effect: String.trim(value)}

      _ ->
        model
    end
  end

  defp parse_definition(line, :matchers, model) do
    case String.split(line, "=", parts: 2) do
      [_key, value] ->
        %{model | matchers: String.trim(value)}

      _ ->
        model
    end
  end

  defp parse_definition(_line, _section, model), do: model

  defp parse_attributes(value) do
    value
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&casbin_token_to_atom/1)
  end

  defp casbin_token_to_atom(token) do
    case Map.fetch(@known_casbin_atoms, token) do
      {:ok, atom} -> atom
      :error -> String.to_existing_atom(token)
    end
  rescue
    ArgumentError ->
      reraise ArgumentError,
              "Unknown Casbin token #{inspect(token)}. " <>
                "Add it to @known_casbin_atoms in #{__MODULE__} if it is a valid PERM model token.",
              __STACKTRACE__
  end

  # ============================================================================
  # Validation
  # ============================================================================

  defp validate_model(model) do
    cond do
      model.request_definition == %{} ->
        {:error, :missing_request_definition}

      model.policy_definition == %{} ->
        {:error, :missing_policy_definition}

      model.matchers == "" ->
        {:error, :missing_matchers}

      true ->
        {:ok, model}
    end
  end

  # ============================================================================
  # Built-in Models (Common Patterns)
  # ============================================================================

  @doc """
  Returns a basic ACL model configuration.

  Simple subject-object-action matching without roles.

  ## Examples

      iex> model = PrismaticAuth.Policy.Model.acl_model()
      iex> String.contains?(model, "[request_definition]")
      true

  """
  @spec acl_model() :: String.t()
  def acl_model do
    """
    [request_definition]
    r = sub, obj, act

    [policy_definition]
    p = sub, obj, act

    [policy_effect]
    e = some(where (p.eft == allow))

    [matchers]
    m = r.sub == p.sub && r.obj == p.obj && r.act == p.act
    """
  end

  @doc """
  Returns a RBAC model configuration with role hierarchy.

  ## Examples

      iex> model = PrismaticAuth.Policy.Model.rbac_model()
      iex> String.contains?(model, "[role_definition]")
      true

  """
  @spec rbac_model() :: String.t()
  def rbac_model do
    """
    [request_definition]
    r = sub, obj, act

    [policy_definition]
    p = sub, obj, act

    [role_definition]
    g = _, _

    [policy_effect]
    e = some(where (p.eft == allow))

    [matchers]
    m = g(r.sub, p.sub) && r.obj == p.obj && r.act == p.act
    """
  end

  @doc """
  Returns an ABAC model configuration with attribute-based matching.

  ## Examples

      iex> model = PrismaticAuth.Policy.Model.abac_model()
      iex> String.contains?(model, "[matchers]")
      true

  """
  @spec abac_model() :: String.t()
  def abac_model do
    """
    [request_definition]
    r = sub, obj, act

    [policy_definition]
    p = sub_rule, obj_rule, act

    [policy_effect]
    e = some(where (p.eft == allow))

    [matchers]
    m = eval(p.sub_rule) && eval(p.obj_rule) && r.act == p.act
    """
  end

  @doc """
  Returns a RBAC with domains model configuration.

  ## Examples

      iex> model = PrismaticAuth.Policy.Model.rbac_with_domains_model()
      iex> String.contains?(model, "dom")
      true

  """
  @spec rbac_with_domains_model() :: String.t()
  def rbac_with_domains_model do
    """
    [request_definition]
    r = sub, dom, obj, act

    [policy_definition]
    p = sub, dom, obj, act

    [role_definition]
    g = _, _, _

    [policy_effect]
    e = some(where (p.eft == allow))

    [matchers]
    m = g(r.sub, p.sub, r.dom) && r.dom == p.dom && r.obj == p.obj && r.act == p.act
    """
  end
end
