# Development notes

## Roadmap

Done:
- Representation (`clause/6` + `alive/1`, Id invariant, Role/InferenceRule split)
- ANL loop skeleton (tautology deletion, dup-literal merge, subsumption, pure literal deletion)
- Proof output
- KBO ordering (ordered resolution + factoring)
- Subsumption weight/literal-count pre-filter
- Bag literal ordering (multiset-of-multisets, equality-aware)
- Superposition + equality resolution + equality factoring
- Heuristics (weight/age two-queue given-clause selection, input clauses drained FIFO first)
- UR-resolution (strictly additive, capped resolvent count, nucleus/electron shape)

Remaining:
- Subsumption indexing (Sign-Predicate/Arity index)
- Incremental pure literal deletion
- Set-of-support?
- Demodulation / rewriting by unit equations

## Previous mistakes and pitfalls

- False `Satisfiable` = stop-everything bug
- Id invariant: assign only after parents exist — proof reconstruction's sort-as-topo-order depends on it.
- Never retract a clause fact; "killing" = retract `alive/1` only.
- Merge duplicate literals on clause creation — unmerged, a clause can get subsumed by its own stale duplicate form and get lost. `prepare_clauses/2` is the single place this happens, fused with weighing so a clause can never have merged literals but a stale `Weight`.
- Weight-based given-clause selection can starve heavy *input* axioms out of the database forever (inference partners only ever come from the asserted set) — drain input clauses (`Parents == []`) FIFO before the weight/age policy runs at all. Distinct from the `GRP001-5` selection-function pitfall above: that one broke completeness by gating *generation*; this one is only about *order*, but order still needs this guard to stay fair in practice.
- Never let filtering logic (tautology/pure-literal/subsumption) discard the empty clause.
- Check literal maximality *after* unification, not before (`PUZ001-1`).
- Selection functions ≠ ordering: "prefer negative literals" breaks Horn clauses needing their head (`GRP001-5`) — validate any selection function separately.
- `literal_sign_atom/3`: only ever call it with `Sign` *unbound*, unless the
  atom argument is itself a pattern `~`/1 can't match (e.g. `(L = R)`). With
  `Sign` pre-bound to `pos` and a free atom it silently succeeds on `~L`,
  handing back the whole `~L` as the "atom" — this is what broke `literal_bag/2`
  for negative literals. Never share one pre-bound `Sign` across two literals
  either.
- Equality is symmetric, so every rule that unifies one *side* of an equation
  must enumerate both orientations (`select_equation/5`) — nothing in the
  superposition side conditions picks an orientation for you.
- Superposition: into variables never (structural, via `subterm_position/4`);
  from a variable side never (`\+ var(FromLHS)`). Only the not-smaller side of
  an into-equation may be rewritten.
- TPTP has no `~(S = T)`: negated equality must print as `S != T`, else the
  derivation won't parse (our `=` is at 405, so it would print as `~a=b`).
- Set-of-support: selection bonus only, never a generation gate.
- UR-resolution: strictly additive — "required when Horn" sounds sound but regressed empirically.
- UR-resolution's real cost is resolvent COUNT feeding `O(k²)` subsumption downstream, not the
  (cheap, unindexed) electron search itself — bound the output, not the search.
  `call_with_inference_limit/3` is the wrong tool: on exceeding its limit it unifies `Result`
  with `inference_limit_exceeded` as a normal *solution*, so wrapping it inside `findall/3`
  injects an unbound clause template into the result list — traced through `prepare_clause/2`,
  that becomes a silently-manufactured empty clause (false `Unsatisfiable`). Use `findnsols/4`
  (true builtin, module `system`, no import needed) to cap count instead.
- A resolvent-count cap must pull out and unconditionally keep every refutation (empty-clause
  result) *before* truncating, not just order a single nucleus's own attempts
  empty-clause-first — enumerating many nuclei in one call (e.g. UR's Role B trying every alive
  multi-literal clause as a candidate nucleus) means a later nucleus's refutation can land past
  a purely count-based cutoff even though each nucleus individually tries its own refutation
  first.
- Never pre-collect `alive_clause/6` candidates into a list before searching it: a
  `findall`-collected term is a single term, so reusing it for two different literals shares its
  variables and can silently lose an inference that needs the same unit axiom against two
  different bindings. `alive_clause/6` renames fresh on every call — call it fresh every time.
- A free-variable guard must destructure and check a *concrete* field (e.g. `is_list/1` on a
  clause's `Literals`), never a bare `\+ Term = pattern` — unifying a free variable against any
  pattern always succeeds, so that check can never fire on the one case it exists to catch.
- `discard_siblings_if_chosen_subsumed/3` can violate "never let filtering logic discard the
  empty clause" (above) in a crowded batch: if the chosen clause is backward-subsumed and some
  *other* new clause also subsumes it and sorts earlier than the empty clause in list order, the
  empty clause gets discarded along with everything else. Pre-existing, not rule-specific, but a
  higher-volume rule (like UR) raises the odds of hitting it — fixed by unconditionally
  preserving any empty clause present in the batch regardless of which clause was picked as the
  subsumer.
- Testing: One problem per isolated process with a hard time limit.
