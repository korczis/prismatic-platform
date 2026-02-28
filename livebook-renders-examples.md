# Livebook Renders - Konkrétní Příklady

## 1. Golden Set Upload Panel

```elixir
import Kino

# File upload widget
upload = Kino.Input.file("Upload Golden Set (JSON/CSV)")
dataset_info = Kino.Frame.new()

Kino.render(upload)
Kino.render(dataset_info)

# Po uploadu
golden_data =
  upload
  |> Kino.Input.read()
  |> then(fn
    %{file_ref: ref, client_name: name} ->
      content = Kino.Input.file_path(ref) |> File.read!()
      Jason.decode!(content)
    nil ->
      []
  end)

# Info panel
Kino.Frame.render(dataset_info,
  Kino.Markdown.new("""
  ## Dataset Loaded
  - **Records**: #{length(golden_data)}
  - **File**: #{upload.client_name || "None"}
  - **Types**: #{golden_data |> Enum.map(& &1["label"]) |> Enum.frequencies() |> inspect()}
  """)
)
```

**Co vidíš**: Upload button → po výběru souboru → automaticky info panel s počtem řádků

## 2. Threshold Slider s Live Metrics

```elixir
import Kino

threshold = Kino.Input.range("Threshold", 0.0..1.0, default: 0.95, step: 0.001)
Kino.render(threshold)

# Live výsledky (přepočítávají se při změně)
t = Kino.Input.read(threshold)

result = evaluate_golden_set(golden_data, t)

Kino.Markdown.new("""
## Live Results (threshold: #{t})
- **FPR**: #{result.fpr} 📊
- **TPR**: #{result.tpr} 📈
- **Cases**: #{result.tp + result.fp + result.tn + result.fn}
- **Best?**: #{if result.fpr < 0.05, do: "✅ GOOD", else: "❌ TOO HIGH"}
""")
```

**Co vidíš**: Slider → při tažení se čísla mění v reálném čase → ihned víš dopad

## 3. Confusion Matrix Heatmap

```elixir
import Kino

confusion = %{tp: 156, fp: 23, tn: 892, fn: 12}

# Render jako tabulka + barvy
html = """
<div style="font-family: monospace;">
  <h3>Confusion Matrix</h3>
  <table style="border-collapse: collapse;">
    <tr>
      <td style="border: 1px solid; padding: 10px; background: #22c55e;">TP: #{confusion.tp}</td>
      <td style="border: 1px solid; padding: 10px; background: #ef4444;">FP: #{confusion.fp}</td>
    </tr>
    <tr>
      <td style="border: 1px solid; padding: 10px; background: #ef4444;">FN: #{confusion.fn}</td>
      <td style="border: 1px solid; padding: 10px; background: #22c55e;">TN: #{confusion.tn}</td>
    </tr>
  </table>
</div>
"""

Kino.HTML.new(html)
```

**Co vidíš**: Zelené = dobré (TP, TN), Červené = špatné (FP, FN) → ihned vidíš kvalitu

## 4. Top False Positives Table

```elixir
import Kino

# Nejhorší FP cases
top_fps = [
  %{id: "case_001", score: 0.97, actual: "no_drift", reason: "High variance in metrics"},
  %{id: "case_045", score: 0.94, actual: "no_drift", reason: "Anomalous feature X"},
  %{id: "case_123", score: 0.91, actual: "no_drift", reason: "Temporal edge case"}
]

Kino.DataTable.new(top_fps, name: "🔴 Worst False Positives")
```

**Co vidíš**: Interaktivní tabulka → můžeš klikat, sortovat, filtrovat → vidíš co engine dělá špatně

## 5. Case Detail Introspection

```elixir
import Kino

case_id = Kino.Input.text("Case ID", default: "case_001")
detail_button = Kino.Control.button("Analyze Case")

Kino.render(Kino.Layout.grid([case_id, detail_button]))

Kino.listen(detail_button, fn _ ->
  send(self(), {:analyze_case, Kino.Input.read(case_id)})
end)

receive do
  {:analyze_case, id} ->
    # RPC call pro detail
    trace = get_case_trace(id)

    Kino.render(Kino.Markdown.new("""
    ## Case Analysis: #{id}

    ### Input Features
    ```
    #{inspect(trace.features, pretty: true)}
    ```

    ### Detection Steps
    1. **Trinity Score**: #{trace.trinity_score}
    2. **SEADF Score**: #{trace.seadf_score}
    3. **Final Decision**: #{trace.decision}
    4. **Confidence**: #{trace.confidence}

    ### Why This Decision?
    #{trace.reasoning}
    """))
end
```

**Co vidíš**: Textbox + button → zadáš ID → detailní rozklad, proč engine rozhodl tak jak rozhodl

## 6. Interactive Mode Comparison

```elixir
import Kino

modes = [:seadf_full, :seadf_fixed, :single_best]

results =
  modes
  |> Enum.map(fn mode ->
    result = evaluate_golden_set(golden_data, 0.95, mode)
    %{mode: mode, fpr: result.fpr, tpr: result.tpr}
  end)

Kino.DataTable.new(results, name: "Mode Comparison")
```

**Co vidíš**: Srovnání všech módů vedle sebe → ihned vidíš, který je nejlepší
