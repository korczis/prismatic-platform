# JWT Canonical-Only Minimal Patch

## Summary
Minimal changes to make JWT endpoints return canonical format only, matching non-JWT endpoints.

## Changes Required

### 1. `create_jwt/2` - Remove wait branching (Lines 405-410)

**Current:**
```elixir
if wait do
  # Synchronous mode - wait for completion and return canonical
  create_and_wait(conn, params, timeout_ms)
else
  # Async mode - return wrapper immediately
  create(conn, params)
end
```

**Change to:**
```elixir
if wait do
  # Synchronous mode - wait for completion and return canonical
  create_and_wait(conn, params, timeout_ms)
else
  # Async mode - return canonical skeleton immediately
  # Extract interpret flag
  interpret = params["interpret"] == "true" || params["interpret"] == true

  analysis_params =
    params
    |> Map.take([
      "content",
      "image_url",
      "caption",
      "platform",
      "mode",
      "metadata",
      "external_id",
      "title"
    ])
    |> normalize_params()
    |> Map.put("workspace_id", workspace_id)
    |> Map.put("api_key_id", api_key.id)
    |> store_interpret_flag(interpret)

  with {:ok, analysis} <- Analysis.create_analysis(analysis_params) do
    conn
    |> put_status(:accepted)
    |> render(:canonical, analysis: analysis)
  end
end
```

### 2. `create_and_wait/3` - Never render :create (Lines 876-880)

**Current:**
```elixir
if completed.status == "completed" do
  # Return canonical JSON at root
  conn
  |> put_status(:ok)
  |> render(:canonical, analysis: completed)
else
  # Timeout or failed - return wrapper
  conn
  |> put_status(:accepted)
  |> render(:create, analysis: completed)
end
```

**Change to:**
```elixir
# Always return canonical, adjust status code based on completion
status_code = if completed.status == "completed", do: :ok, else: :accepted

conn
|> put_status(status_code)
|> render(:canonical, analysis: completed)
```

### 3. `show_jwt/2` - Remove format param branching (Lines 512-517)

**Current:**
```elixir
# Return canonical or wrapper based on format parameter
if format == "canonical" && analysis.status == "completed" do
  render(conn, :canonical, analysis: analysis)
else
  render(conn, :show, analysis: analysis)
end
```

**Change to:**
```elixir
# Always return canonical, adjust status code based on completion
status_code = if analysis.status == "completed", do: :ok, else: :accepted

conn
|> put_status(status_code)
|> render(:canonical, analysis: analysis)
```

## Key Points

1. **No new parameters** - Remove format param handling
2. **No dual shapes** - Always render :canonical
3. **JWT auth preserved** - No changes to authentication
4. **Minimal changes** - Only 3 function modifications
5. **Status differentiation** - Via HTTP status codes (200 vs 202), not response shape

## Testing Focus

1. JWT async create (wait=false) - should return canonical skeleton with 202
2. JWT sync create (wait=true, completed) - should return full canonical with 200
3. JWT sync create (wait=true, timeout) - should return canonical skeleton with 202
4. JWT show (completed) - should return full canonical with 200
5. JWT show (processing) - should return canonical skeleton with 202
6. JWT show (failed) - should return canonical skeleton with 202

## Migration Impact

- **Breaking change** for JWT clients expecting wrapper format
- Clients must adapt to parse canonical format at root level
- Status now in meta.status instead of data.status
- No data wrapper - all fields at root

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
