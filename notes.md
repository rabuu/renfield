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

Remaining:
- UR-resolution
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
- Testing: One problem per isolated process with a hard time limit.
