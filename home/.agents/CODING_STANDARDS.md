# Coding Standards

Global bar across repos. Repo docs extend or override; skip checks linters/formatters enforce.

## 1. Minimum Codebase
- **Reuse ladder:** (1) Needed? (2) In codebase? (3) Stdlib/native? (4) Installed dep? (5) Write minimal readable code.
- **Read callers first:** check callers, tests, configs, exports; reuse primitives and respect seams.
- **Deletion test:** delete before adding. No speculative hooks, flags, or abstractions; delete wrappers that add complexity instead of deduplicating callers. Never trade cold readability, error handling, or boundary validation for brevity.

## 2. Self-Explanatory Code
- **Names carry meaning:** full domain-accurate English (`window_title`, `timeout_ms`), no cryptic abbreviations; append units (`_ms`, `_px`, `_bytes`).
- **Top-down reading order:** public entrypoint first, private helpers below. Name non-trivial regexes, predicates, and magic literals as constants.
- **Comments explain why, never what:** invariants, external quirks, ordering, trade-offs; refactor confusing code instead.
- **Cold-readable without AI.**

## 3. Architecture & SOLID Without Bloat
- **Deep modules at real seams (SRP, ISP):** hide complexity behind small interfaces; one cohesive concept per file matching its name.
- **Control flow up, data flow down:** branching/orchestration at entrypoints; pure, linear, deterministic leaf helpers.
- **Small, flat functions:** guard clauses and early returns; target <50 lines (ceiling ~70).
- **One adapter = no seam (DIP):** inject deps or add interfaces only across real variation or I/O boundaries.
- **Composition + typed records (OCP, LSP):** replace primitive obsession, positional tuples, ad-hoc dicts, and inheritance with small typed records; expose plain data directly, encapsulate only to enforce invariants.

## 4. Failure Modes & State
- **Fail loudly at boundaries:** validate external inputs, assert invariants early, propagate/handle errors explicitly (no silent swallows or bogus fallbacks).
- **Exhaustive switches/matches:** avoid catch-alls that mask new states.
- **Local, bounded state:** declare close to use, avoid shared mutable globals or sprawling closures, release resources cleanly.
- **Concurrency & MTBF:** serialize shared state/scripts with locks or queues; never drop rapid inputs via non-blocking try-locks or un-cleared cooldowns; guard async reads against overwriting newer in-flight writes (busy/generation checks); verify target identity (PID/ID) before signalling or killing.

## 5. Regression-Driven Tests & Anti-Slop Metrics
- **Real regressions only:** fail when behavior breaks, stay green across internal refactors. Omit/delete tests mirroring internals, getters, language/library basics, duplicates, or tautologies.
- **Test public seams with real events:** contract/integration tests at module, CLI, and UI-interaction boundaries; mock external boundaries only. Never guess UI/runtime behavior when a fast headless check can send real clicks, keys, or scroll events.
- **Risk-tiered coverage (never chase uniform 80% line coverage):**
  - *Core logic, parsers, state machines, CLI/API boundaries:* ~70–85% branch/seam coverage.
  - *Interactive UI & views:* real mount + event + geometry smoke tests over line-percentage quotas.
  - *Glue, styling, static config:* 0% unit tests — rely on linters and one boot smoke check.
- **Health metrics:**
  - *Test-to-code ratio:* keep around **0.15–0.35** (above ~0.5 signals test slop).
  - *Blind-spot ratio:* **0%** of interactive subsystems left completely untested at the behavior level.
  - *Bug escape rate:* **<10%** of merged PRs needing a follow-up `fix:` within 7 days.
  - *Gate speed:* full local suite **<30–60s** so every change runs deterministic checks before LLM review.
- **Tests are production code:** minimal, isolated (never leak host runtime/config state), deterministic, free of personal or machine-specific data.

## 6. PR Self-Evaluation Gate
Before committing/opening a PR, pass all six:
1. **Net code health:** simpler, clearer, no larger than needed.
2. **Scope discipline:** single concern (~<200 LOC target, 1 subsystem); mechanical refactors separate from behavioral changes, and large refactors require behavioral smoke coverage first.
3. **Cold readability:** human reviews the diff without AI.
4. **Minimalism (anti-slop):** smallest surgical diff that fixes the root cause; reject speculative helpers, boilerplate, and unnecessary "+hundreds of lines" bloat — nothing new can be deleted without hurting clarity.
5. **Test value:** every added/changed test guards a real regression at a public seam.
6. **Verification:** linters, deterministic tests, and live checks (including rapid/concurrent input stress tests) passed on final diff.
