# Modular libraries in EXP

November 24, 2026 · Discovery brief. The workflow, file layout and labels below are proposals. Existing Design Language release verification is in progress.

## How the library maps to EXP

| In the code library | In EXP | What carries the history |
| --- | --- | --- |
| Folder such as `components/forms` | Folder in a Library navigator. Opening a component reveals its page tab and board. Library pages can mirror the hierarchy where it helps. | Repo path plus stored mapping. Moving a page or board is independent of moving a code file. |
| Component such as Button | One canonical component source with an editable board or workspace. States, variants and specimen artboards can share that source. | One independently stored design record keyed by its component ID, paired with the relevant code paths and external symbol IDs. |
| Token file or partial | A token group or source-file view in Design Language. Show the authored value, resolved value, mode, aliases and owning file. | The authored source file and key. Generated CSS or bundled JSON retain provenance to the editable input. |
| Usage in a product file | Read-only linked instance with editable slot content and permitted instance overrides. | Library ID, component ID and approved revision, with a cached snapshot for offline use. |
| Draft or review | A separate working revision of the source component. The board can switch between **Approved** and **Working Draft**. | Design and code changes tied together by a changeset/review ID and their baseline revisions. |

Use IDs for identity and paths for navigation and Git history. One component can have an implementation, stylesheet, story and tests. One file can define more than one component. A board can present several examples of a component without creating extra component identities. Library navigation can start from the repo tree while leaving ordinary artboards, pages and tabs useful for freeform design.

## Storage and history

EXP already has stable component and artboard IDs, and its bridge can store source path, revision, ownership and a baseline digest. The current `.designpkg` contains a single `document.json` plus deduplicated binary assets. A library workspace should prototype independently saved design records alongside the existing code. A repack of the current document would still rewrite the canvas model as a unit.

Example adapter layout. The repo chooses its code and token paths.

```text
components/forms/button.ts
components/forms/button.scss
tokens/color.tokens.json
tokens/space.tokens.json
tokens.resolver.json
.expsync/
  expsync.json
  components/
    <button-id>.json
  assets/
  changes/
    <changeset-id>.json
```

Keep component-specific bindings with that component. The library-level file holds shared configuration and format version. A targeted edit to Button should yield a small, deterministic change to Button's record and the mapped source inputs in the reviewed changeset. Before applying, show the actual changed files and a separate list of downstream dependents. A token edit can affect many components while changing one authored token file.

A component's history can aggregate the design record and mapped code files, show a paired change once where there is an explicit association, and retain entries that touched only one side. An entry exposes **Design** and **Code** details, dates, author and links to the underlying commit or review. Support file renames through recorded mappings and whatever rename history Git provides. Git path filtering and single-file rename following are usable building blocks. [Git log documentation](https://git-scm.com/docs/git-log)

The DTCG resolver can compose multiple token sources and mode overlays by reference. An adapter for a modular library should preserve those source boundaries, resolution order and aliases. For existing CSS and SCSS, start with named declarations and known source locations. Show computed and unsupported values for reference and edit the mapped authoring input when supported. [DTCG Resolver Module 2025.10](https://www.designtokens.org/tr/2025.10/resolver/)

## Using a library from another document

1. Insert the approved component into a product file. Keep the source read-only there and show the revision in use. Preserve supported instance overrides.
2. Choose **Open Source Component** to open its board in the library workspace. Carry the exact component and revision from the instance so the owner can compare the version in use with the latest approved version.
3. Choose **Create Draft** or **Propose Changes**, based on available access. A draft records the approved design and code baseline. Changed code comes back through the existing changeset and conflict-detection plan.
4. Reviewers compare approved and draft versions in both media. An authorized maintainer can approve, merge and publish for use under the library's policy. A solo owner with permission can complete those steps in one flow. Connected repositories enforce their own branch, review and merge rules. [GitHub protected branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches)
5. When a new approved revision is available, consuming files show **Update Available** and preview the upgrade. Default to a pinned approved revision so work can be reproduced. Explore opt-in tracking of approved updates after the pinned workflow works. Pending drafts can be previewed without changing existing instances.

Show an unavailable source or inaccessible draft explicitly. Use the cached approved snapshot in consumer documents so those files stay usable offline.

## Component header and wording to sketch

Try a **Component Header** above or beside the source board, with **Approved** and **Working Draft** as version views. Start with component name, revision, workflow status, **History**, and the next action the user has permission to take. Use text and an icon for status. Editing permission and approval are separate signals. Include the linked code paths and review links in details so the header stays compact. Keep variant and state switching inside the chosen revision.

| Main action in EXP | Detail when Git is connected |
| --- | --- |
| Get Latest | Fetch the latest source and review what changed. Confirm before applying those changes to the workspace. |
| Create Draft | Create a working revision based on the approved version. |
| Submit for Review | Open a pull request when the repository adapter supports it. |
| Merge Changes | Apply the approved change to the target branch when policy permits. |
| Publish to Library | Make the approved revision available to consuming files. |
| View History | Show design revisions, commits and review links. |

Use outcome-based labels up front. Put exact terms such as *pull request*, base branch, and commit SHA next to relevant actions and history details for people working across both tools. A pull request is a proposal to merge changes into a target branch, which is why **Submit for Review** fits the intent in EXP. [GitHub pull requests](https://docs.github.com/en/pull-requests/reference/pull-requests)

## Two useful slices before team workflow

- **Find in Document.** Open with **⌘F**, **Edit → Find in Document…**, or the magnifying glass in the page tabs. Search the current document's pages, artboards, component sources, and visible instances. Filter by type, page, or component name. Enter reveals the selected result on its page or opens the component source. Connected libraries depend on stable cross-document locators and permissions.
- **Design Language · Table / Code.** Both views edit the same Design Language. Start with an editable JSON draft for the current document and copyable CSS/SCSS export views. Preserve IDs, groups, names, mode values and aliases through edits or renames. Show parse and validation errors with line locations. Preview adds, changes and removals, then apply as one undoable transaction with live bindings resolved. Preserve the selected group and search when flipping views and keep an unapplied draft visible. The precedent is VS Code's graphical Settings and JSON editor over the same settings data. Library-backed authoring can use the same preview with the actual source files and write-back vocabulary once the adapter supports it. [VS Code User and workspace settings](https://code.visualstudio.com/docs/configure/settings)

[Combined development build checklist](DESIGN-LANGUAGE-PLAN.md#combined-development-build-checklist)

## First library prototype

After v2.9 acceptance, extend the existing local component contract and changeset work. Prove the shape with two components sharing a token. Show that editing one component yields a scoped Git diff, moving a file preserves its component identity, refreshing against a newer baseline can detect a conflict, and a consumer keeps its approved revision during draft review. Use one local repo and the existing Start/CEM fixture. Revisit the file schema once this test has real code and design diffs.

The status header and paired history are the next design pass. Hosted storage, team permissions, automatic Git operations, and plan entitlements remain open points for that pass. Native status and search should be verified with keyboard and VoiceOver. Any web equivalents should expose status changes and selection appropriately. [W3C status messages](https://www.w3.org/WAI/WCAG21/Understanding/status-messages.html) · [WAI-ARIA combobox pattern](https://www.w3.org/WAI/ARIA/apg/patterns/combobox/)
