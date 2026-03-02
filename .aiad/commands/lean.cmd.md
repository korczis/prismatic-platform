# /lean

## Description

Executes Lean 4 code or proves a theorem. This command uses the `lean-specialist` agent to generate
and verify Lean 4 code.

## Command Specification

`command-spec yaml id: "lean" name: "/lean" version: "1.0.0" agent: "lean-specialist.v1" parameters: - name: "code" type: "string" required: true description: "The Lean 4 code to execute or the theorem to prove."`

## Usage `/lean "theorem hello_world : 2 + 2 = 4 := rfl"`

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
