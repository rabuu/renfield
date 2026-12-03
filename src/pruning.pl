:- module(pruning, [merge_duplicate_literals/2, delete_tautologies/2, prune_pure_literals/3]).
:- use_module(prelude, [op(410, fy, ~)]).
:- use_module(clauses, [alive_clause/6, kill/1, opposite_sign_literal/2, literal_sign_atom/3, literal_is_equality/1]).
%=======================================
% PRUNING irrelevant clauses
%=======================================

%---- DUPLICATE LITERAL MERGING ----%

dedup_literals([], []).

dedup_literals([Literal|RestOfLiterals], [Literal|RestOfDeduped]):-
    exclude(==(Literal), RestOfLiterals, RestWithoutDuplicates),
    dedup_literals(RestWithoutDuplicates, RestOfDeduped).

merge_duplicate_literals([], []).

merge_duplicate_literals([clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfClauses],
                         [clause(Id, DedupedLiterals, Parents, Role, InferenceRule, Weight)|RestOfMerged]):-
    dedup_literals(Literals, DedupedLiterals),
    merge_duplicate_literals(RestOfClauses, RestOfMerged).

%---- TAUTOLOGY DELETION ----%

% A tautology contains a literal and its exact negation.
is_tautology(Literals):-
    member(Literal, Literals),
    opposite_sign_literal(Literal, Negated),
    member(OtherLiteral, Literals),
    OtherLiteral == Negated,
    !.

% s = s is a tautology (must use ==, never unify s against itself).
is_tautology(Literals):-
    member(Literal, Literals),
    literal_sign_atom(Literal, pos, (LHS = RHS)),
    LHS == RHS,
    !.

% s = t together with its flipped negation ~(t = s) is also a tautology,
% the exact-negation check above only catches ~(s = t).
is_tautology(Literals):-
    member(Literal, Literals),
    literal_sign_atom(Literal, pos, (LHS = RHS)),
    member(OtherLiteral, Literals),
    literal_sign_atom(OtherLiteral, neg, (OtherLHS = OtherRHS)),
    OtherLHS == RHS,
    OtherRHS == LHS,
    !.

delete_tautologies([], []).

delete_tautologies([clause(_, Literals, _, _, _, _)|RestOfClauses], Survivors):-
    is_tautology(Literals),
    !,
    delete_tautologies(RestOfClauses, Survivors).

delete_tautologies([Clause|RestOfClauses], [Clause|RestOfSurvivors]):-
    delete_tautologies(RestOfClauses, RestOfSurvivors).

%---- PURE LITERAL DELETION ----%

has_complementary_partner(Literal, Clauses):-
    opposite_sign_literal(Literal, Complement),
    member(clause(_, OtherLiterals, _, _, _, _), Clauses),
    member(OtherLiteral, OtherLiterals),
    \+ \+ (Complement = OtherLiteral),
    !.

is_pure_literal(Literal, Clauses):-
    \+ literal_is_equality(Literal),
    \+ has_complementary_partner(Literal, Clauses).

clause_has_pure_literal([Literal|_], Clauses):-
    is_pure_literal(Literal, Clauses),
    !.

clause_has_pure_literal([_|RestOfLiterals], Clauses):-
    clause_has_pure_literal(RestOfLiterals, Clauses).

delete_pure_literal_clauses(Clauses, Survivors):-
    partition_pure(Clauses, Clauses, Discarded, Kept),
    ( Discarded == []
    -> Survivors = Kept
    ;  delete_pure_literal_clauses(Kept, Survivors)
    ).

partition_pure([], _, [], []).
partition_pure([clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfClauses], AllClauses,
               [clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfDiscarded], Kept):-
    clause_has_pure_literal(Literals, AllClauses),
    !,
    partition_pure(RestOfClauses, AllClauses, RestOfDiscarded, Kept).
partition_pure([Clause|RestOfClauses], AllClauses, Discarded, [Clause|RestOfKept]):-
    partition_pure(RestOfClauses, AllClauses, Discarded, RestOfKept).

% Clauses from Candidates whose Id is in SurvivorIds.
select_survivors([], _, []).
select_survivors([clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfCandidates], SurvivorIds,
                 [clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfSurvivors]):-
    memberchk(Id, SurvivorIds),
    !,
    select_survivors(RestOfCandidates, SurvivorIds, RestOfSurvivors).
select_survivors([_|RestOfCandidates], SurvivorIds, Survivors):-
    select_survivors(RestOfCandidates, SurvivorIds, Survivors).

% Kill database clauses whose Id isn't a survivor -- only the alive/1 flag
% is retracted, the clause fact itself is never touched.
kill_non_survivors(SurvivorIds):-
    alive_clause(Id, _, _, _, _, _),
    \+ memberchk(Id, SurvivorIds),
    kill(Id),
    fail.
kill_non_survivors(_).

% Run pure literal deletion to a fixed point over DatabaseClauses ++ PendingClauses,
% keep the surviving PendingClauses, kill any discarded DatabaseClauses in place.
prune_pure_literals(DatabaseClauses, PendingClauses, NewPendingClauses):-
    append(DatabaseClauses, PendingClauses, AllLiveClauses),
    delete_pure_literal_clauses(AllLiveClauses, Survivors),
    findall(Id, member(clause(Id, _, _, _, _, _), Survivors), SurvivorIds),
    select_survivors(PendingClauses, SurvivorIds, NewPendingClauses),
    kill_non_survivors(SurvivorIds).
