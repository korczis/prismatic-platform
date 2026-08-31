# Spec

Loading of milestone specifications from disk (YAML or JSON) into `Prismatic.Milestones.Spec`.

_Path: `apps/prismatic/lib/prismatic/milestones/spec`_

## Navigation

- **Parent**: [milestones/](../README.md)
- **Children**: (leaf directory) # RDME:NO_CHILDREN

## Modules

- `Prismatic.Milestones.Spec.Loader` — resolves a key or path (`.aiad/milestones/<key>.milestone.yaml`
  by default), decodes deterministically, builds the spec, and names the sibling projection cache
  (`<key>.gitlab.json`). It never writes to a spec file.

[Up to prismatic](../../../../README.md)
