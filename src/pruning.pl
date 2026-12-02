:- module(pruning, [delete_tautologies/2, prune_pure_literals/3]).
:- use_module(prelude, [op(410, fy, ~)]).
:- use_module(clauses, [clause/7, opposite_sign_literal/2]).
%=======================================
% PRUNING clauses that don't help
%=======================================

%---- TAUTOLOGY DELETION ----%

% A tautology contains a literal and its exact negation.
is_tautology(Literals):-
    member(Literal, Literals),
    opposite_sign_literal(Literal, Negated),
    member(OtherLiteral, Literals),
    OtherLiteral == Negated,
    !.

delete_tautologies([], []).

delete_tautologies([clause(_, Literals, _, _, _, _, _)|RestOfClauses], Survivors):-
    is_tautology(Literals),
    !,
    delete_tautologies(RestOfClauses, Survivors).

delete_tautologies([Clause|RestOfClauses], [Clause|RestOfSurvivors]):-
    delete_tautologies(RestOfClauses, RestOfSurvivors).

%---- PURE LITERAL DELETION ----%
% NOTE: `=` is excluded unconditionally

literal_is_equality(~ Atom):-
    !,
    functor(Atom, '=', 2).

literal_is_equality(Atom):-
    functor(Atom, '=', 2).

has_complementary_partner(Literal, Clauses):-
    opposite_sign_literal(Literal, Complement),
    member(clause(_, OtherLiterals, _, _, _, _, _), Clauses),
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
partition_pure([clause(Id, Literals, Parents, Role, InferenceRule, Weight, Alive)|RestOfClauses], AllClauses,
               [clause(Id, Literals, Parents, Role, InferenceRule, Weight, Alive)|RestOfDiscarded], Kept):-
    clause_has_pure_literal(Literals, AllClauses),
    !,
    partition_pure(RestOfClauses, AllClauses, RestOfDiscarded, Kept).
partition_pure([Clause|RestOfClauses], AllClauses, Discarded, [Clause|RestOfKept]):-
    partition_pure(RestOfClauses, AllClauses, Discarded, RestOfKept).

% Clauses from Candidates whose Id is in SurvivorIds.
select_survivors([], _, []).
select_survivors([clause(Id, Literals, Parents, Role, InferenceRule, Weight, Alive)|RestOfCandidates], SurvivorIds,
                 [clause(Id, Literals, Parents, Role, InferenceRule, Weight, Alive)|RestOfSurvivors]):-
    memberchk(Id, SurvivorIds),
    !,
    select_survivors(RestOfCandidates, SurvivorIds, RestOfSurvivors).
select_survivors([_|RestOfCandidates], SurvivorIds, Survivors):-
    select_survivors(RestOfCandidates, SurvivorIds, Survivors).

% Mark database clauses dead if their Id isn't a survivor
kill_non_survivors(SurvivorIds):-
    clause(Id, Literals, Parents, Role, InferenceRule, Weight, alive),
    \+ memberchk(Id, SurvivorIds),
    retract(clause(Id, Literals, Parents, Role, InferenceRule, Weight, alive)),
    assertz(clause(Id, Literals, Parents, Role, InferenceRule, Weight, dead)),
    fail.
kill_non_survivors(_).

% Run pure literal deletion to a fixed point over DatabaseClauses ++ PendingClauses,
% keep the surviving PendingClauses, mark any discarded DatabaseClauses dead in place.
prune_pure_literals(DatabaseClauses, PendingClauses, NewPendingClauses):-
    append(DatabaseClauses, PendingClauses, AllLiveClauses),
    delete_pure_literal_clauses(AllLiveClauses, Survivors),
    findall(Id, member(clause(Id, _, _, _, _, _, _), Survivors), SurvivorIds),
    select_survivors(PendingClauses, SurvivorIds, NewPendingClauses),
    kill_non_survivors(SurvivorIds).
