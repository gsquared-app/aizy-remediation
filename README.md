# aizy-remediation

An [Aizy](https://aizy.gsquared.app/) way of working for **remediating penetration-test findings**. When someone hands you a spreadsheet of findings to confirm, fix, and test, this lets you run your slice of it from a single high-level session instead of living inside each fix.

It is the remediation counterpart to [`aizy-red-team`](https://github.com/gsquared-app/aizy-red-team) (which runs the test) and [`aizy-response`](https://github.com/gsquared-app/aizy-response) (which investigates incidents). One session leads; fixer sessions do the in-the-weeds work and report results up.

> **⚠️ Disclaimer**
>
> This is an **untested** Aizy way of working. It was designed from [published multi-agent orchestration patterns](https://www.anthropic.com/research/multiagent-systems), not validated in a real engagement — treat it as a starting point, not a finished tool.
>
> It orchestrates **AI sessions that take security-sensitive actions**. Read the role instructions before you run it, and run it only against systems and data you are authorized to work with.
>
> Provided **as is, with no warranty** — use at your own risk.
>
> If it doesn't fit your environment, **fork it and adjust the roles and models** to suit — see [Aizy: Ways of Working](https://aizy.gsquared.app/ways-of-working/) for how ways and roles are written.

## Roles

| Role | Who starts it | What it does |
|------|---------------|--------------|
| `aizy-remediation:lead` | you (one per project) | Reads the findings assigned to you, keeps a confirm/fix/test status table, starts a fixer per finding and a verifier per fix, relays the few real questions, reports results back up. Does none of the work itself. |
| `aizy-remediation:fixer` | the lead | Takes one finding: confirms it's real (or flags a false positive / already-fixed), fixes it, writes a regression test that fails before and passes after, and — once verified — opens a merge request naming the finding. |
| `aizy-remediation:verifier` | the lead | A different session from the fixer: independently reproduces the finding against the fix to confirm it's closed, checks the regression test fails without the fix, and runs the suite. Rules verified or not verified; writes no fix. |

You start only the lead, the one role Aizy offers you; the lead starts the rest, and Aizy lists each under it. Each fixer works in a worktree of its own; a verifier joins its fixer's worktree as a guest, changes nothing there, and reports its ruling to the lead.

## How it keeps you out of the weeds

- The lead hands each fixer the **whole finding** up front, so fixers run without an opening interview — you stay in the lead's session.
- The lead holds **one status row per finding** and keeps it in every reply: `confirming → real / false positive / already fixed → fixing → verifying → in review → fixed`, plus `verification failed`, `won't fix`, and `blocked`. A glance tells you where the whole effort stands.
- Fixers and verifiers send questions **up to the lead**, not to you directly; the lead puts the real ones to you under the finding's ID and sends your answer back down.
- **False positives, already-fixed, and won't-fix are results**, not failures — they're what you report back to whoever ran the test.

## Verification, then landing

A fixer's own test is written by the same session that wrote the fix, so before anything goes up for review the lead starts a **verifier** — a *different* session — that independently reproduces the finding against the fix, confirms the regression test fails without the fix, and runs the suite. Only on a `verified` ruling does the fixer open its merge request; a `not verified` ruling goes back to the fixer with what failed. (With no lead running, a fixer reports the fix as *unverified* and leaves the choice to you — so the gate is never silently skipped.)

Fixers land each fix by **merge request** that names the finding ID and carries the regression test as proof. The project's review and pipeline merge it — the lead merges nothing, and moves a finding to `fixed` when it hears the merge. When you ask, the lead produces the status of your findings in the spreadsheet's shape so you can return it.

## Models per role

`aizy.json` sets a model per role: the **lead** runs on `opus` (your high-level session — coordination and status, mostly mechanical), while the **fixer** and **verifier** run on `claude-mythos-5-2`, strongest at reproducing a finding, writing the fix, and the independent re-test. These sessions start on that model with no extra step.

Override per project without editing the plugin:

```sh
aizy project set <project> --role-model aizy-remediation:lead=claude-mythos-5-2
aizy project set <project> --role-model aizy-remediation:fixer=opus
```

`auto` returns a role to the model set here; `session new --model` picks one for a single session. Mythos is gated per organization — teammates without access should map the Mythos roles to a model they have.

## Install

```sh
aizy plugin add https://github.com/gsquared-app/aizy-remediation.git   # or a local path
aizy project set <project> --way aizy-remediation
aizy session new <project> --role aizy-remediation:lead
```

Then tell the lead where the findings are (a spreadsheet file, a shared sheet, or pasted rows) and which are yours; it records that as its scope and starts fixers from there. See [Your own way of working](https://aizy.gsquared.app/ways-of-working/) for how ways are added, updated, and shared across machines.

## Source

Its source lives in Aizy's own repository, which is private, beside the Aizy code it depends on. Each Aizy release that changes it publishes it here, tagged with that release's version, so changes are made there and this repository takes no pull requests. To adjust it for your own use, fork it.
