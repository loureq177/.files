# Coding Standards

Global engineering bar across all repositories. Repo-specific docs extend or override these rules; skip checks already enforced by linters or formatters.

## 1. Minimum Codebase
- **Climb the reuse ladder before writing code:** (1) Does it need to exist? (2) Already in this codebase? (3) Standard library or native platform feature? (4) Already-installed dependency? (5) Only then write the minimum readable code.
- **Read callers first.** Check callers, tests, configs, and exports before editing so you reuse existing primitives and respect seams.
- **Apply the deletion test.** Delete before adding. Avoid speculative hooks, flags, or abstractions for imagined futures; if removing a wrapper or helper removes complexity rather than duplicating it across callers, delete it. Never sacrifice cold readability, error handling, or trust-boundary validation for brevity.

## 2. Self-Explanatory Code
- **Names carry the meaning.** Use full, domain-accurate English names (`window_title`, `timeout_ms`) rather than cryptic abbreviations (`wt`, `ot`, `mm`). Append units to measurements (`_ms`, `_px`, `_bytes`).
- **Read top-down.** Place the public entrypoint at the top of each file and private helpers below in reading order. Name non-trivial regexes, predicates, and magic literals as constants so control flow reads like prose.
- **Comments explain why, never what.** Refactor confusing code instead of narrating it in comments or PR threads. Reserve comments for non-obvious invariants, external quirks, ordering constraints, or trade-offs the code cannot express.
- **Understandable without AI.** Every file and diff must make immediate sense to a human reading it cold.

## 3. Architecture & SOLID Without Bloat
- **Deep modules at real seams.** Hide complex internals behind a small, obvious interface (Single Responsibility + Interface Segregation). Each file owns one cohesive concept; its name must reflect everything inside.
- **Push control flow up, data flow down.** Keep orchestration and branching near entrypoints; keep leaf helpers pure, linear, and deterministic.
- **Keep functions small and flat.** Prefer guard clauses and early returns over nested blocks. Keep functions under ~50 lines (hard ceiling ~70) so each fits in working memory.
- **One adapter means no seam.** Inject dependencies and introduce interfaces/protocols only where behavior genuinely varies or crosses an I/O boundary (Dependency Inversion without ceremonial single-implementation abstractions).
- **Prefer composition and typed data.** Replace primitive obsession, positional tuples, and ad-hoc dicts with small typed records. Expose plain data directly; encapsulate with behavioral methods only when an invariant must be enforced (Open/Closed + Liskov via composition over inheritance).

## 4. Failure Modes & State
- **Fail loudly at boundaries.** Validate external inputs and assert critical invariants early; propagate or handle errors explicitly rather than silently swallowing them or returning bogus fallbacks.
- **Handle cases exhaustively.** Prefer exhaustive switches/matches over catch-all branches that mask new states.
- **Keep state local and bounded.** Declare variables close to use, avoid shared mutable globals or sprawling closures, and release resources cleanly.

## 5. Regression-Driven Tests
- **Guard real regressions only.** Every test must fail when real behavior breaks and stay green across internal refactors. Omit or delete tests that mirror implementation details, verify library/language basics, duplicate existing coverage, or assert tautologies.
- **Test through the public seam.** Prefer focused integration or contract tests at module and I/O boundaries over brittle tests coupled to private helpers. Mock only external boundaries.
- **Treat tests as production code.** Keep fixtures minimal, isolated, deterministic, and free of personal or machine-specific data.

## 6. PR Self-Evaluation Gate
Before committing or opening a PR, verify every change passes all six checks:
1. **Net code health:** Leaves the codebase simpler, clearer, and no larger than necessary.
2. **Scope discipline:** Single concern; mechanical refactors separated from behavioral changes.
3. **Cold readability:** A human can review the diff without asking an AI to explain it.
4. **Minimalism:** No new file, abstraction, branch, or helper can be deleted without hurting clarity.
5. **Test value:** Every added or changed test guards a real regression at a public seam.
6. **Verification:** Linters, tests, and live checks ran and passed on the final diff.
