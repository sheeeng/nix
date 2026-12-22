---
applyTo: ".github/workflows/**"
---

# GitHub Actions Workflows

- `.github/workflows/actions.lock` pins every step-level action, including
  transitive dependencies, to a commit SHA. Workflow files use readable tags,
  for example `actions/checkout@v7`. Do not ask to pin a step-level action to
  a SHA in a workflow file. A reference is a repository/ref pair; action
  subpaths do not distinguish references. `actions.lock` lists each
  workflow's reference set under `workflows`, and each distinct reference
  once under `dependencies`. A dependency's own `uses` list names further
  references as keys, each with its own entry under `dependencies`; follow
  each key to that entry to find links deeper in the chain, rather than
  expecting a `uses` list nested inline. When a workflow adds a
  repository/ref pair, changes a tag, or removes its last use of a
  repository/ref pair, check that `actions.lock` changed to match, even if
  another workflow already uses that pair. Repeating an identical action
  call, or removing one of several identical calls, needs no lockfile
  change: nothing in the graph moves. When a workflow adds or removes an
  action path under a repository/ref pair it keeps using, including the
  repository-root action itself, walk the chain the edit reaches, as deep as
  it goes, and also check the action manifest at each locked commit along
  the way: a transitive dependency the manifest adds is not yet in
  `actions.lock`, so walking the recorded graph alone can miss it. Ask for an
  addition only when that walk finds a pin or a `uses` link actually
  missing; another subpath under the same pair can already provide it, and
  the lockfile then needs no change. A path can still fail at the locked
  commit even when its pin and link are both present, if that path did not
  exist yet at that commit; confirm the path exists there, not only at the
  current tag, and if you cannot inspect the locked commit yourself, ask the
  author to run `gh actions-lock --verify` rather than assume it does. Before
  asking to remove a pin or a `uses` link, check every remaining path that
  could still need it, including other paths in the same workflow, not only
  other workflows.
- Calls to reusable workflows in `organization/reusable-workflows` use
  `@default-branch` on purpose. Reusable workflows can still be referenced by
  tag. The lockfile does not pin these calls. Do not ask to pin them to a SHA.
- gh-aw compiles `*.lock.yml` files and pins their actions. They are not in
  `actions.lock`.
