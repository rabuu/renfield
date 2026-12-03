# Development notes

## Roadmap

Done:
- Representation (`clause/6` + `alive/1`, Id invariant, Role/InferenceRule split)
- ANL loop skeleton (tautology deletion, dup-literal merge, subsumption, pure literal deletion)
- Proof output
- KBO ordering (ordered resolution + factoring)
- Subsumption weight/literal-count pre-filter

Remaining:
- Subsumption indexing (Sign-Predicate/Arity index)
- Incremental pure literal deletion
- Given-clause selection (still FIFO; `Weight` unused)
- Equality / superposition
- Set-of-support
- UR-resolution (optional)

## Previous mistakes and pitfalls

- False `Satisfiable` = stop-everything bug
- Id invariant: assign only after parents exist — proof reconstruction's sort-as-topo-order depends on it.
- Never retract a clause fact; "killing" = retract `alive/1` only.
- Merge duplicate literals on clause creation — unmerged, a clause can get subsumed by its own stale duplicate form and get lost.
- Never let filtering logic (tautology/pure-literal/subsumption) discard the empty clause.
- Check literal maximality *after* unification, not before (`PUZ001-1`).
- Selection functions ≠ ordering: "prefer negative literals" breaks Horn clauses needing their head (`GRP001-5`) — validate any selection function separately.
- `literal_sign_atom/3`: never share one pre-bound `Sign` across two literals — decompose independently, compare after.
- Set-of-support: selection bonus only, never a generation gate.
- UR-resolution: strictly additive — "required when Horn" sounds sound but regressed empirically.
- Testing: One problem per isolated process with a hard time limit.
