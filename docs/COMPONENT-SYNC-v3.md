# Component sync for EXP 3.0

December 16, 2026 · Proposal for testing. Pricing, hosting and release scope remain open.
Build on [the sync contract](COMPONENT-SYNC-v2.8.md) and [modular libraries](MODULAR-LIBRARY-PLAN.md).

## The first demo

Open a library folder without signing in. Insert its Button into two product files.
From one instance open the source and change the focus ring in a draft. Show the
before and after in both modes, the one authored value that changed, and which
components use it. The second file still looks exactly as it did yesterday.
After a developer accepts the change and publishes a revision, either file can
preview it, keep its current version or update independently. Reopening offline
preserves the chosen revision, label and allowed overrides.

## One person can work in several places

Keep one editor and one optional identity. A library belongs to a personal
workspace or an organization. Display the destination and role alongside the
library name before submitting anything. Switching clients must never redirect
an existing draft. Joining a team does not transfer personal work.

| Context | Available workflow | Authority |
| --- | --- | --- |
| Local, signed out | Import, inspect, edit a draft, compare, export, detect conflicts, refresh and pin | Local files and explicit file access |
| Personal account | Same local workflow plus existing browser account features | No implicit upload or native session |
| Team workspace | Shared review queue, approval rules, paired history, audit and coordinated publishing | Membership per workspace, role per library and repository policy |

Keep solo workflows free under the existing decision. Test charging for shared
governance. A solo developer can use Git independently. A team viewer may
also own a different library. Check access again on every server action.
On loss of access stop pending submissions, explain why and retain personal
work. Decide team cache retention and offline access policy before a pilot.

## Where version control lives

- **Mac** owns editing, local snapshots, accessible comparisons, baseline checks
  and update previews. A draft can exist before a Git branch does.
- **Web** offers review by link to authorized colleagues without a Mac. Show
  Approved and Draft, text differences, affected consumers where known, comments
  and decision history. Start with private static previews. Public documentation
  requires explicit publication. No browser editor dependency.
- **Connected repository** owns code, branches, pull requests and merge rules.
  Pair the component record and mapped files in one review. EXP stores review
  links and publication metadata. Avoid a second competing merge history.
  Start with exported changesets and manual review links. Choose a provider
  only after testing with a partner. Defer EXP-hosted repositories until a team
  without Git demonstrates a need for them.

A reviewer can approve a specific draft digest. A maintainer can merge subject
to repository policy. A new edit invalidates approval. Merge alone does not
publish. Publish only a verified matching design and code revision. A failed
build leaves the previous published revision available. Rollback publishes
a new revision referencing a prior accepted pair. Never rewrite history.

## First engineering steps

1. **FEAT-100 + 083, read-only.** Use one existing fixture in working and control.
   Read its manifest, map one component to multiple relative paths and serialize
   a versioned record in temporary storage. Include library ID, stable component
   ID, symbol, contract, baseline revision and source digests. Keep paths out of
   identity. Test identical output twice, a moved file, duplicate IDs, missing
   mappings and a changed contract. Require explicit relinking on ambiguity.
   No repository code execution, account, network or document writes.
2. **083, owner verification.** Import one static source and two instances.
   Verify named states, slots, keyboard and VoiceOver, save/reopen and offline
   snapshots. Preserve ordinary documents. Verify before the next mutating slice.
3. **084.** Export a scoped proposal with expected and proposed values.
   Show unsupported edits separately. Verify the control tree is unchanged
   and reimport after external application yields an empty diff.
4. **085.** Preview refresh across two documents. Test removed variants,
   renamed tokens and incompatible overrides. Preserve the old pin on failure.
5. **086 discovery.** Prototype browser review using the existing fixture
   comparison page and synthetic data. Test a designer, reviewer and maintainer
   flow including rejected access. Gate live service work on the offer,
   privacy, authentication and repository decisions. Keep 087 independent.

| Compared with the imported baseline | Safe preview |
| --- | --- |
| Only library changed | Offer update |
| Only draft changed | Keep draft |
| Both arrived at the same value | Mark reconciled |
| Both diverged or target disappeared | Block that proposal, show all versions and allow rebase or fresh export |

## Release decisions

Recommend the complete local round trip as the 3.0 release criterion.
Treat team review as a separate pilot until tested. Ask pilot teams who can
publish, whether previews or source can leave their environment, and whether
they require an existing Git provider. Test the review with someone who never
opens EXP. If previews cannot be hosted, test a local review package first.

Branch from main for 2.9.x fixes. Bring released fixes forward into the v3
branch and rerun the round trip. Keep release numbering and feeds unchanged
during discovery.
