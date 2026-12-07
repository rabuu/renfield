# Development notes

## Implementation overview

### Vs. `template.pl` / the assignment

- ordered resolution/factoring, superposition, equality, resolution/factoring, UR-resolution.
- Replaced `cnf/3` with `clause/6` (Id, Parents, Role, InferenceRule, Weight)
- Wired up the template's subsumption code (intro/forward/backward) and its equality-symmetric clauses.
- `initialise_deduction` now actually preprocesses (tautology deletion, subsumption, pure-literal deletion).
- Replaced the template's plain FIFO clause selection with a real heuristic.
- Added exception-safe stream handling and a catch-all SZS `Error` status.

### From the course content — implemented directly

- ANL loop / given-clause algorithm (`ToBeUsed`/`CanBeUsed`, saturation) — *ANL Loop*.
- Tautology deletion, introspective/forward/backward subsumption — *Syntactic Refinements*.
- Pure literal deletion — *Syntactic Refinements*.
- Ordered resolution/factoring restricted to maximal literals under a term ordering — *Syntactic Refinements*.
- Knuth-Bendix Ordering (weight, variable condition, symbol precedence) — *Syntactic Refinements*.
- Superposition, equality resolution, equality factoring with the course's exact ordering/maximality side conditions — *Superposition*.
- Unit-resulting (UR) resolution — nucleus/electron terminology taken directly from the page — *Syntactic Refinements*.
- Clause weighing feeding both KBO and given-clause selection — *General Heuristics*.

### Special implementation techniques (not the naive version)

- Append-only `clause/6` facts plus a separate `alive/1` flag, so "killing" a clause never breaks ancestor links needed for proof reconstruction.
- `clause_signature/4`: a sorted key pre-filter that rules out most subsumption attempts before the expensive exact literal-matching check.
- A deferred-unification trick in `subterm_position/4` that finds a superposition rewrite position via backtracking instead of explicit enumeration.
- `findnsols/4`-bounded UR-resolution: caps resolvent *count*, not search effort.
- Equality-symmetric literal dedup (`s=t`/`t=s` as one literal) and equality-symmetric subsumption matching,
  needed for soundness, not spelled out on the course pages.
- A `survivor_id/1` scratch dynamic predicate (assert/retract, first-argument indexed).

### Added, not from the course directly

- Age/weight ratio alternation for given-clause selection.
- UR-resolution's resolvent-count cap (`ur_resolvent_limit/1`, `ur_nucleus_limit/1`).
- `$true`/`$false` and multi-arity `cnf/4`/`cnf/5` TPTP annotation support in the reader.

## Roadmap

Done:
- Representation (`clause/6` + `alive/1`, Id invariant, Role/InferenceRule split)
- ANL loop skeleton (tautology deletion, dup-literal merge, subsumption, pure literal deletion)
- Proof output
- KBO ordering (ordered resolution + factoring)
- Subsumption weight/literal-count pre-filter
- Subsumption signature pre-filter
- Bag literal ordering (multiset-of-multisets, equality-aware)
- Superposition + equality resolution + equality factoring
- Heuristics (weight/age selection ratio, input clauses drained FIFO first, linear)
- UR-resolution (strictly additive, capped resolvent count, nucleus/electron shape)
- `clause_signature/4` cleanup (2026-12-04): `database.pl`'s `clean_orphaned_signatures/0`,
  called from `pruning.pl`'s `prune_pure_literals/3`, drops signature entries once a
  clause is neither alive nor still a live candidate. Caught and fixed a real bug in the
  first version during implementation (see "Profiling findings" below) — keep set must
  be alive-OR-pending, not alive-only. Bounds growth (39,043 → 11,466 on the same
  `LCL064-1` run that originally exposed the leak) but doesn't fix the `ResourceOut`
  crashes themselves — that's the choicepoint-stack issue below, a different resource
  entirely.

Remaining:
- Optimize pure-literal-deletion?
- UR-resolution: make the search deterministic/greedy instead of combinatorial, like
  `vibed`'s `ur_chain_/4` (commit to the first matching electron per literal, chase a
  nucleus to a unit/empty result in one pass, no backtracking over which literal
  survives or over multiple candidate electrons) — see "Remaining timeouts" below for
  why this is a *possible* optimization, not a scoped fix: it's unverified and carries
  real regression risk (changes which resolvents UR-resolution finds), bigger than a
  self-contained change.
- Error resistance (`initialise_deduction`, `filter_for_clauses`)

### Remaining timeouts (2026-12-04): `ResourceOut`, not `Timeout` — diagnosed, not yet fixed

6 problems still fail at the 60s budget: `KRS005-1`, `NLP043-1`, `SET777-1` (`sat`),
`LCL064-1`, `SYN556-1` (`hard`), `LCL171-3+Eq` (`eq_ax`). Re-ran each at a generous 150s;
of the 4 that completed, **all 4 hit `error(resource_error(stack), stack_overflow{...})`**
rather than a clean `Timeout`: `LCL064-1` @86.7s, `LCL171-3+Eq` @144.5s, `SYN556-1`
@161.2s, `SET777-1` @231.9s, `NLP043-1` @987.8s (`KRS005-1` not individually confirmed).
Each exceeded its own nominal time budget before erroring — `call_with_time_limit`'s
alarm doesn't win the race against the resource error.

Diagnosed on `LCL064-1` by calling `loop:atp_loop/5` directly (bypassing `prove/2`'s
`call_with_time_limit`/`catch`, which swallows the raw exception) and catching it:
`stack_overflow{choicepoints:22731, depth:1038, environments:1019, stack_limit:1048576,
...}`. Two things this rules out: **not** deep-recursion growth (depth 1038 after
1000+ loops means `atp_loop/5` is tail-recursing close to 1:1 with loop count, not
ballooning); **not** primarily `clause_signature/4` bloat (that's real, 39,043 facts
vs 1,007 live `clause/6`, but it lives in the dynamic-predicate database, not the stack
that overflowed — see the roadmap item above). What actually overflowed: ~22 live
choicepoints accumulating per loop, never reclaimed — a *latent, pre-existing* issue,
not something this session's selection/subsumption fixes introduced. The old code was
simply too slow to ever get anywhere near 1000+ loops within any budget, so this ceiling
was never reached before; the speedups didn't cause it, they unmasked it.

**The `vibed` branch solves `SYN556-1` in 0.47s / 53 loops** (confirmed directly,
byte-identical problem file) against `main`'s 1000+ loops without a solution. First
hypothesis — `main`'s `ur.pl` `ur_nucleus/4` role `b` unindexedly scans *every* alive
multi-literal clause whenever the given clause is a unit (already named in the pitfalls
below, cost never fixed), vs. `vibed`'s indexed `literal_key_index/2` lookup for the
same purpose — **was tested directly and disproven**: sampled role-b's actual candidate
count at depth ~400 and ~950 (near the crash), got 23 and 32 respectively — a mild,
roughly linear growth, not an explosion. Indexing it would only shave a modest constant
factor (this problem has just ~2 real predicates, so an index wouldn't discriminate much
anyway), not close a 20x loop-count gap. **Lesson applied from this session's earlier
misattribution (`take_clause/4` vs `select_survivors/3`): verify a hypothesis by direct
measurement before implementing a fix for it — this one didn't survive the check.**

Real picture: `next_id` reached 64,092 by the crash point against only 1,007 ever
asserted — ~62 clauses created per loop, a similar generation *rate* to `FLD001-3`
(~54/loop, solved in 115 loops). The gap is loop *count*, not per-loop cost — `main`
needs ~20x more loops than `vibed` to reach the same proof. Best remaining lead: `vibed`'s
UR-resolution (`ur_chain_/4`) commits greedily/deterministically to the first matching
electron per literal in one pass; `main`'s UR-resolution (`ur.pl`) backtracks over which
literal survives and over multiple candidate electrons per literal — a combinatorial
search that could plausibly need many more loops to stumble onto the same short proof.
Logged in the roadmap above as a *possible* optimization, not a scoped fix: changing
UR-resolution's search strategy changes which resolvents it finds, which is a bigger,
riskier change than this session's other two fixes and needs full-suite regression
testing before it could be trusted — explicitly not pursued this session.

## Previous mistakes and pitfalls

- A cache/signature table keyed by clause Id must be cleaned up against
  "alive OR still a live candidate", never "alive only". `clause_signature/4`
  is written once, at generation time, by `preparation.pl` — nothing ever
  recomputes it later. Since `assert_clause/1` only fires for the clause
  chosen as the given clause each loop, every other clause is merely
  "pending" (not yet alive) for as long as it sits in `ToBeUsed`. A
  first-pass cleanup using `\+ alive(Id)` as the drop condition wiped a
  clause's signature the very next loop after it was generated — including
  ones that go on to be *chosen* in some future loop, which then get
  asserted alive with no signature at all, forever (nothing re-creates it).
  Caught by checking the actual count after the fix (52, suspiciously far
  below `alive/1`'s 968) rather than trusting "it's bounded now, done" —
  the right fix keeps alive-or-pending (`prune_pure_literals/3`'s own
  `AllLiveClauses`), since anything outside that set really was filtered
  out permanently and its signature can never be read again either way.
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
- A two-clause recursive list filter where the first clause's head shares
  variables with an *output* argument (e.g. `take_clause(Id, [Clause|Rest],
  Clause, Rest) :- Clause = clause(Id,...), !.`) is quadratic, not O(n) —
  every failed match on the way to the target binds the outputs before the
  cut tests whether it should have. Not GC, not stack shifts (checked via
  `statistics/2` counters — both unchanged across a slow call); the fix is to
  destructure the key field explicitly and test it (`CId == Id`) *before*
  constructing any output, as a single if-then-else clause. Bit three times
  across two sessions (`heuristics.pl`'s `take_clause/4`, `pruning.pl`'s
  `select_survivors/3`, `subsumption.pl`'s `list_subsumption/3` via
  `select/3`) — check for this shape anywhere else a clause is pulled out
  of a list by key. The third occurrence had an extra multiplier:
  `prelude.pl` sets `occurs_check=true` globally, which makes binding a
  fresh variable to a term O(term size) — so `select/3` built its `Rest`
  output list (one occurs-checked cons per element) for every *candidate*
  it tried, including ones the caller was about to reject, not just on
  success. Measured ~400x slower than `occurs_check=false` in isolation on
  the same list. `member/2` pays a smaller version of the same tax (~22x)
  since it builds no output at all — worth checking any other hot
  `select/3` call before assuming `member/2` is "the same thing but
  slower".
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
- `take_clause/4` (68 calls!) dominating at 49.4% turned out to be
  **quadratic, not a missing heap** — see "Done" above. Fixed.
  `$memberchk/3` (17.6%) was initially mis-attributed to subsumption below;
  it's actually `pruning.pl`'s `select_survivors/3` (also quadratic, same
  root cause as `take_clause/4`) — also fixed, see "Done" above. Isolated by
  direct microbenchmark, not just profile-table reading: always confirm a
  profile hotspot's *caller* before designing a fix around it, a flat
  percentage doesn't tell you which of several candidate call sites it is.
- `lists:member_/3` + `lists:select3_/4` (~20.7% combined) looked like
  remaining subsumption-indexing evidence here, but **this attribution was
  also wrong** — see the 2026-12-04 update below for the caller-resolved
  re-check (same mistake as `take_clause/4`, caught the same way: don't
  trust a flat profile-table line's predicate name, trace its actual
  callers).
- The subsumption *check* primitives themselves are cheap per-call (<1%
  each) — the cost is candidate/literal-match enumeration volume, not the
  unification work itself. (The <1% figure is `clause_subsumed/2`'s own
  self-time; see below for what its *callers* cost once `clause_subsumed/2`
  runs 1.3M times.)
- Pure-literal costs are <2% total — **wrong, see 2026-12-04 update**: this
  figure only counted `has_complementary_partner/2`'s own self-time, not
  its `member/2` children, which turned out to be the single largest
  `member/2` consumer in the system.
- FLD001-3's refutation (see its SZS output) uses zero `=` literals — pure
  UR-resolution over ordinary predicates — so it says nothing about
  demodulation one way or the other. Don't cite this run as evidence against
  demodulation on equality problems, only as evidence it's irrelevant to
  *this specific* problem.
- **The fix itself**: both predicates were a two-clause recursive list filter
  whose first clause bound its *output* arguments during head unification
  *before* testing whether the current element was the one it wanted — see
  the pitfall entry below for the general shape. Rewrote both as a single
  if-then-else clause (`CId == Id` tested first). 500→8000 elements:
  `take_clause/4` went 0.004s→1.32s (quadratic, 4x/doubling) to
  0.0002s→0.0027s (linear, 2x/doubling); `select_survivors`'s id-membership
  check went similarly from 0.004s→0.24s(@4000) to equally linear.
  **No priority queue was needed or built** — once both scans are linear,
  selection cost on an 8000-clause list is a few ms, negligible.
- **The id-membership lookup, specifically**: first version used
  `library(assoc)` for O(log n) lookup; the course template only loads
  `library(time)`, so swapped to a `survivor_id/1` dynamic predicate
  (`assertz`/`retractall`, looked up via SWI's automatic first-argument
  indexing) to stay within core ISO Prolog — turned out *faster* than assoc
  too (`FLD001-3` 20.9s → 13.1s). `survivor_id/1` and its two helpers
  (`clear_survivor_ids/0`, `assert_survivor_ids/1`) now live in
  `database.pl` next to `clause/6`/`alive/1`/`equality_present` (it's
  dynamic-predicate state like those); `pruning.pl` just consumes it via
  `select_survivors/2`/`kill_non_survivors/0`.
- **Verification**: zero regressions, zero behavior change — `PUZ001-1`'s
  proof is byte-identical modulo the CPU-time line, `FLD001-3`'s proof uses
  the exact same clause ids throughout every version of this fix. Full-suite
  result (with the `library(assoc)` version; the dynamic-predicate version
  only had `PUZ001-1`+`FLD001-3` re-checked, not the full suite, per request):
  **21/25 → 22/25** (`SET845-2+Eq` timeout → solved @ 55.7s); `FLD001-3`
  37.4s → 20.9s (→ 13.1s with the dynamic-predicate swap).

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

### Update (2026-12-04): caller-resolved re-check of the subsumption-indexing attribution

Before implementing the "Subsumption indexing" roadmap item as scoped, re-profiled with
`profile_procedure_data/2`'s caller breakdown (not the flat table) to check which
predicate was actually responsible for `clause_subsumed/2`'s 1,318,905 calls and
`member_/3`'s 14.5M box entries. Real breakdown on `FLD001-3`:

- `clause_subsumed/2`'s callers: `list_subsumption/3` 46% of calls (~25% of total
  runtime once its own cost is folded in), `database_forward_subsumption/2` 27% of
  calls (~4.6% of runtime), `database_backward_subsumption/1` 27% of calls (~1.5% of
  runtime). So the two *database*-side predicates — the ones a bucket index would
  actually speed up — together account for only **~6%** of this problem's runtime; the
  in-memory batch filter (`list_subsumption/3`) is the much bigger cost, because its
  `select/3` call pays the `occurs_check` tax (see the pitfall entry above) on every
  candidate.
- `member_/3`'s 14.5M box entries: 54% from `pruning:has_complementary_partner/2`
  (pure-literal deletion), 42% from `subsumption:all_atp_literals/2`. Neither is
  `list_subsumption/3`'s `select/3` (that's `select3_/4`, separately 93% attributable to
  `list_subsumption/3`). So the "~20.7% combined" estimate from 2026-12-03 bundled two
  different costs (one real, one not what it looked like) under one profile line.

**Fixed (both in one change, see "Done" in the roadmap above)**: `list_subsumption/3`'s
`select/3` → `member/2` + an id-based removal only on success (no `Rest` list built for
rejected candidates), and a Sign-Predicate/Arity key-subset filter inserted into
`clause_subsumed/2` itself (new `clause_signature/4` in `database.pl`, written once per
clause by `preparation.pl`, new `literal_key/2`/`clause_keys/2` in `terms.pl`) — this
one applies to *all three* call sites uniformly, including the two database-side ones,
without needing the bucket index at all. Soundness: if clause D subsumes clause C, every
key in D's literals also appears in C's — proved from `all_atp_literals/2`'s own
matching rules (equality-symmetric cases included: a `=` literal's key doesn't depend
on argument side, so symmetry is safe by construction) and checked with **zero
violations** across all 13,225 ordered clause pairs in `FLD001-3`'s real run (173 of
which are true subsumptions).

Result: `FLD001-3` ~13s → **7.49s**, same proof (identical clause ids throughout).
`PUZ001-1` and `SWV010-1` (the `sat` canary) unaffected. The bucket index itself (the
roadmap item as originally scoped) was **not implemented** — measured at only ~6% of
this problem's runtime, with some narrow-signature problems (`LCL064-1`: 2 distinct
keys total) likely to see a small net regression from the lookup indirection, it didn't
clear the bar for a self-contained, low-risk change; left on the roadmap. Pure-literal
deletion's `has_complementary_partner/2` is now the largest known unaddressed cost
(~17%, corrected from the "<2%" self-time-only figure above) and the natural next
target, but isn't a drop-in reuse of the new key scheme — it iterates a different,
shrinking clause set during its own fixpoint.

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
