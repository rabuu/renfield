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
- Heuristics (weight/age selection ratio, input clauses drained FIFO first) —
  **note:** "two-queue" was aspirational; see Remaining, this is actually the
  #1 perf bottleneck.
- UR-resolution (strictly additive, capped resolvent count, nucleus/electron shape)

Remaining, ranked by profiled evidence (see "Profiling findings" below), not guesswork:
- **Given-clause selection is a flat list, not a heap** (`heuristics.pl`
  `lightest_id/2` + `take_clause/4`) — O(n) rescan of the whole `ToBeUsed`
  list twice per loop, cost grows as the list grows. Measured 49.4% of total
  runtime on `FLD001-3` across just 68 calls. Replace with a real priority
  queue (e.g. a pairing heap, or two sorted structures polled by the existing
  ratio). Highest expected payoff of anything on this list — implicated in
  every multi-hundred-loop timeout (`sat` x3, `hard` x2) and the FLD001-3
  near-miss itself.
- **Subsumption indexing** (Sign-Predicate/Arity index, like `vibed` had) —
  second-largest measured cost (~38% combined across `memberchk`/`member_`/
  `select3_`, traced to `list_subsumption/3`'s unindexed `select/3`
  backtracking over every candidate). Clearest real evidence: `LCL171-3` and
  `SET845-2` (no extra equality axioms) solve in 0.49s/0.008s; their `+Eq`
  siblings (same problem + explicit reflexivity/symmetry/congruence axiom
  clauses) time out at 60s — same inference rules, just more clause volume to
  scan linearly. A throughput problem, not a missing-capability one.
- **Demodulation** — narrower payoff than initially assumed. `FLD001-3`'s
  actual refutation uses zero `=` literals (it's UR-resolution over ordinary
  predicates), so demodulation can't be credited/blamed there at all. Scoped
  only to the `eq`/`eq_ax` problems, and since the equality-free versions of
  the two `+Eq` timeouts already solve fast via superposition alone,
  demodulation isn't what's blocking those either (selection/subsumption
  throughput is) — expect general equality-throughput improvement, not a
  flip on any specific current timeout.
- **Incremental pure literal deletion** — deprioritize. Measured <2% of
  FLD001-3's runtime (`has_complementary_partner/2` + friends); no evidence
  it's currently load-bearing despite being sound to do eventually.
- error resistance (`initialise_deduction`, `filter_for_clauses`)
- Set-of-support?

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

## Profiling findings (2026-12-03)

Ran SWI's `profile/1` around `loop:prove/2` on `FLD001-3` (hard category,
37-43s of its 60s budget — the only near-miss case cheap enough to profile
cleanly) to check whether subsumption indexing / incremental pure-literal
deletion / demodulation (the three gaps vs. the `vibed` branch) were actually
the right things to implement next, instead of guessing from problem names.

Top of the table (42.87s total, 115 loops):

```
Predicate                       Box Entries     Time
heuristics:take_clause/4             68         49.4%
$memberchk/3                     177,436        17.6%
lists:member_/3               14,524,203        10.5%
lists:select3_/4                 645,740        10.2%
...
pruning:has_complementary_partner/2  931,132     1.2%
subsumption:all_atp_literals/2       731,325     0.9%
subsumption:clause_subsumed/2      1,318,905     0.6%
```

Takeaways (folded into the roadmap above):
- `take_clause/4` (68 calls!) dominating at 49.4% means given-clause
  selection — not subsumption, not pure-literal deletion — is the biggest
  lever. It's a flat-list O(n) scan, not the heap the roadmap used to
  describe.
- The `memberchk`/`member_`/`select3_` cluster (~38%) is `list_subsumption/3`'s
  unindexed `select/3` backtracking — this *is* real evidence for subsumption
  indexing, just smaller than selection.
- The subsumption *check* primitives themselves are cheap (<1% each) — the
  cost is candidate enumeration, which an index narrows, not the unification
  work.
- Pure-literal costs are <2% total — not currently hot, despite being sound
  to fix eventually.
- FLD001-3's refutation (see its SZS output) uses zero `=` literals — pure
  UR-resolution over ordinary predicates — so it says nothing about
  demodulation one way or the other. Don't cite this run as evidence against
  demodulation on equality problems, only as evidence it's irrelevant to
  *this specific* problem.

**Sandbox gotcha hit while gathering this:** tried to also profile
`SET845-2+Eq` (one of the `+Eq` timeouts) to get a second data point on the
subsumption-indexing case specifically. `call_with_time_limit`'s 60s alarm
did not fire under the profiler — the process ran 120+ CPU-seconds
unbounded and had to be killed manually; `profile/1` never reached its
reporting phase, since it reports on `Goal`'s normal/exception exit and the
exception never came. Don't trust `call_with_time_limit` to bound a
profiled goal — if profiling something expected to hit the time limit,
either profile a shorter/already-passing proxy instead, or don't rely on
the in-process alarm at all.

## Open review findings (2026-12-03)

Static review of all modules. None of these are triggered by the current suite; all are
reachable on arbitrary TPTP input. Ordered by severity.

1. **FIXED. Pure-literal deletion is unsound with equality — false `Satisfiable`.**
   `pruning.pl` `has_complementary_partner/2` decided purity by *unifiability*. That is only
   sound in an equality-free calculus: the soundness argument builds the model *pointwise*
   (set `P` true exactly on instances of `L`'s atom), which need not be congruent, and
   superposition can create a literal that is not an instance of any existing one. Witness:
   `{a = b, p(a), ~p(b)}` is unsatisfiable, but `~p(a)` doesn't unify with `~p(b)` and
   `p(b)` doesn't unify with `p(a)`, so both non-equality literals were pure, `partition_pure/4`
   dropped both clauses in one pass, and only `a = b` survived → `Satisfiable`.
   Fix applied: `database.pl` gained an `equality_present` flag (`nb_setval`, parallel to
   `clause_counter`), set once from the input by `reader.pl`'s `filter_for_clauses/2` (equality
   is never introduced by any inference rule from non-equality premises, so the input alone
   decides it) and reset per-run in `loop.pl`'s `initialise_deduction/2`. `has_complementary_partner/2`
   now has two clauses: when `equality_present`, decide purity on *predicate symbol + sign*
   (setting `P` constantly true/false is congruent, hence sound); otherwise keep the original
   unifiability-based check, since it's strictly stronger and still sound equality-free (e.g.
   `SWV010-1` solves in 4 ms because of it).

2. **NOT CRITICAL - moved to roadmap**

3. **FIXED. A failing `reconstruct_proof/2` silently discarded a *found* refutation.**
   `loop.pl` `atp_loop/5` clause 1 cut *before* reconstruction, so if it failed the whole loop
   failed and a solved problem printed nothing. Only reachable if a parent id has no `clause/6`
   fact (can't happen today — facts are never retracted), but the blast radius was total.
   Fix applied: `( reconstruct_proof(EmptyClause, Refutation) -> true ; Refutation = [EmptyClause] )`.

4. **NOT CRITICAL - moved to roadmap**

5. **FIXED. Integer input-clause names collided with derived clause ids.** TPTP `<name>` may
   be an integer, and `proof.pl` `display_name/2` prints integers for derived clauses — so
   `cnf(1, axiom, ...)` in the input and derived clause id 1 both printed as `cnf(1, ...)`,
   making `inference(..., [1])` ambiguous (GDV rejects duplicate names). Fix applied in
   `database.pl`'s `assert_input_name/2`: skip a `Name` that's `integer/1`, or that's already
   recorded for another input clause (reachable via `include/1`) — both cases now fall back to
   the internal `Id` in `display_name/2`, same as a derived clause.

6. **NOT CRITICAL - NOT FIXED.** Proof output is written unquoted. `proof.pl` uses `~w` / `write/1`
   / `write_term(_, [numbervars(true)])` throughout. A single-quoted TPTP name or functor prints
   bare and won't re-parse; an uppercase-initial one becomes a *variable*. Cheap partial fix
   would be `~q` for `DisplayId`, `Role`, `DisplayParents` (leaves integers and plain lower-case
   atoms untouched). The term positions are harder — `quoted(true)` would mangle `$false`-style
   atoms, and a functor that is an SWI operator (`mod`, `is`, `xor`, …) prints infix anyway;
   real fix would be a custom writer emitting `=`/`!=` infix and everything else as
   `functor(args)`. Not currently live: the only operator-shaped functor in the local problems
   is `not/1`, which SWI does not declare as an operator.

7. **FIXED. `swi_error_to_SZS/2` left choicepoints into its catch-all.** `time_limit_exceeded`
   matched clauses 1 and 3; `error(resource_error(_), _)` matched 2 and 3 (clause 3's head is a
   bare variable, so it matches anything). Masked today by `prove/2`'s trailing cut, but latent:
   if that cut or anything after the `catch/3` call ever failed, backtracking into clause 3
   would silently rebind a plain `Timeout`/`ResourceOut` to `'Error'` and fire a spurious
   `print_message/2`. Fix applied: `!` added to clauses 1 and 2.
