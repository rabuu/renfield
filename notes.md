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

2. **NOT FIXED, by choice — matches `template.pl`'s own structure.** `loop.pl` `prove/2` calls
   `initialise_deduction/2` before `StartTime` and before `call_with_time_limit/2`, same as
   `template.pl`'s `prove/2`. Only bites if `initialise_deduction/2` itself throws or fails,
   which needs one of: `open/3` raising `existence_error` (missing/misnamed `include/1` target,
   or a `tptp_directory/1` mismatch on the grading machine), `read/1` raising `syntax_error`
   (malformed TPTP file), or `filter_for_clauses/2` plain-*failing* (not throwing) on a
   `fof/4` formula or a source-annotated `cnf/4` — note `catch/3` alone wouldn't fix that last
   one even if `initialise_deduction/2` were moved inside it, since `catch/3` only intercepts
   thrown exceptions, not goal failure; it needs an explicit `-> true ; SZSResult = 'Error'`
   fallback too. None of these are reachable on the local `suite.pl` problems (all plain
   `cnf/3`, clean syntax) — only live if graded against TPTP forms outside that curated set.

3. **FIXED. A failing `reconstruct_proof/2` silently discarded a *found* refutation.**
   `loop.pl` `atp_loop/5` clause 1 cut *before* reconstruction, so if it failed the whole loop
   failed and a solved problem printed nothing. Only reachable if a parent id has no `clause/6`
   fact (can't happen today — facts are never retracted), but the blast radius was total.
   Fix applied: `( reconstruct_proof(EmptyClause, Refutation) -> true ; Refutation = [EmptyClause] )`.

4. **NOT FIXED, by choice.** `filter_for_clauses/2` fails silently on legal TPTP. Only `cnf/3`
   and `include/1` are matched; `include/2` (selective include) and `cnf/4` (source annotation)
   make `read_cnfs/1` fail → no status line (see 2 — same "not reachable on the local `suite.pl`
   problems" reasoning applies here). Would-be fix: add a `throw/1` catch-all — *not* a
   skip-unknown clause, since dropping a clause can turn unsat into sat. Also
   `read_cnfs_from_file/2`'s `close/1` + `set_input/1` aren't under `setup_call_cleanup/3`, so an
   exception leaks the stream and leaves `current_input` dangling.

5. **FIXED. Integer input-clause names collided with derived clause ids.** TPTP `<name>` may
   be an integer, and `proof.pl` `display_name/2` prints integers for derived clauses — so
   `cnf(1, axiom, ...)` in the input and derived clause id 1 both printed as `cnf(1, ...)`,
   making `inference(..., [1])` ambiguous (GDV rejects duplicate names). Fix applied in
   `database.pl`'s `assert_input_name/2`: skip a `Name` that's `integer/1`, or that's already
   recorded for another input clause (reachable via `include/1`) — both cases now fall back to
   the internal `Id` in `display_name/2`, same as a derived clause.

6. **NOT FIXED, by choice.** Proof output is written unquoted. `proof.pl` uses `~w` / `write/1`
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

### Audited and believed correct — don't re-derive

- KBO: variable condition precedes both weight branches; `\+ var(Term1)` guard; precedence
  (arity, then name) total on distinct symbols; `term_greater(T, T)` fails for atoms, compounds
  and vars. Bag ordering uses `==` identity throughout; `literal_maximal/2` tolerates
  `Other == Literal`.
- Maximality is checked after unification in all five base rules.
- Every pre-bound-`Sign` `literal_sign_atom/3` call passes an atom pattern `~`/1 can't match.
- The empty clause survives every filter: `is_tautology([])` fails, `clause_has_pure_literal([], _)`
  fails, and `clause_subsumed/2` only lets an empty clause be subsumed by another empty clause.
  The `discard_siblings_if_chosen_subsumed/3` fix covers the case where the empty clause *is*
  the selected subsumer.
- UR: the Role-B leftmost-pin guard generates each electron assignment containing `ChosenId`
  exactly once; guarding `After` too would wrongly kill legitimate assignments. Roles A and B
  are mutually exclusive per loop. `ur_survivor/3`'s clause order puts the refutation attempt at
  the outermost choicepoint, so the per-nucleus cap can't discard it, and `partition/4` covers
  the across-nuclei case.
- Id invariant holds for all seven constructors (`next_id/1` last, parents already asserted).
- Deletion chain is sound: subsumption and sibling-discarding are equivalence-preserving, so
  computing purity over the reduced live set is legitimate; and two pure literals dropped in one
  `partition_pure/4` pass can never conflict (conflicting literals are mutually
  complementary-unifiable, so neither would be pure). Only the equality case (finding 1) breaks.
- `atp_loop/5` is last-call-optimised — no predicate in the loop body leaves a choicepoint.
  `kill/1` during `fail`-driven iteration over `alive_clause/6` is safe under the logical
  update view.
- Operator plumbing: `subsumption.pl`/`ordering.pl` import no ops but parenthesise explicitly,
  so they build the same terms as prelude's 405/410 declarations.
- `clause_subsumed/2`'s literal-count/weight pre-filter is conservative in the right direction:
  it rejects a few legitimate subsumptions (θ merging two literals, e.g. `{p(X), p(Y)}` over
  `{p(a)}`) but never accepts a wrong one. Condensation is the real fix, not a filter change.
