:- module(pruning, [delete_tautologies/2, prune_pure_literals/3]).
:- use_module(prelude, [op(410, fy, ~)]).
:- use_module(database, [alive_clause/6, kill/1, equality_present/0, survivor_id/1, clear_survivor_ids/0, assert_survivor_ids/1, clean_orphaned_signatures/0]).
:- use_module(terms, [opposite_sign_literal/2, literal_sign_atom/3, literal_is_equality/1]).
%=======================================
% PRUNING irrelevant clauses
%=======================================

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

% s = t together with its flipped negation ~(t = s) is also a tautology.
is_tautology(Literals):-
    member(Literal, Literals),
    literal_sign_atom(Literal, pos, (LHS = RHS)),
    member(OtherLiteral, Literals),
    literal_sign_atom(OtherLiteral, neg, (OtherLHS = OtherRHS)),
    OtherLHS == RHS,
    OtherRHS == LHS,
    !.

% is_tautology/1 applied to a list of clauses, removing matches.
delete_tautologies([], []).

delete_tautologies([clause(_, Literals, _, _, _, _)|RestOfClauses], Survivors):-
    is_tautology(Literals),
    !,
    delete_tautologies(RestOfClauses, Survivors).

delete_tautologies([Clause|RestOfClauses], [Clause|RestOfSurvivors]):-
    delete_tautologies(RestOfClauses, RestOfSurvivors).

%---- PURE LITERAL DELETION ----%

% When equality_present: symbolic-only
has_complementary_partner(Literal, Clauses):-
    equality_present,
    !,
    opposite_sign_literal(Literal, Complement),
    literal_sign_atom(Complement, ComplementSign, ComplementAtom),
    functor(ComplementAtom, Name, Arity),
    member(clause(_, OtherLiterals, _, _, _, _), Clauses),
    member(OtherLiteral, OtherLiterals),
    literal_sign_atom(OtherLiteral, OtherSign, OtherAtom),
    OtherSign == ComplementSign,
    functor(OtherAtom, Name, Arity),
    !.

% When not equality_present: by unifiability
has_complementary_partner(Literal, Clauses):-
    opposite_sign_literal(Literal, Complement),
    member(clause(_, OtherLiterals, _, _, _, _), Clauses),
    member(OtherLiteral, OtherLiterals),
    \+ \+ (Complement = OtherLiteral),
    !.

% True if Literal is a non-equality literal with no complementary partner.
is_pure_literal(Literal, Clauses):-
    \+ literal_is_equality(Literal),
    \+ has_complementary_partner(Literal, Clauses).

% True if some literal of the list is pure.
clause_has_pure_literal([Literal|_], Clauses):-
    is_pure_literal(Literal, Clauses),
    !.

clause_has_pure_literal([_|RestOfLiterals], Clauses):-
    clause_has_pure_literal(RestOfLiterals, Clauses).

% Discard clauses with a pure literal, to a fixed point.
delete_pure_literal_clauses(Clauses, Survivors):-
    partition_pure(Clauses, Clauses, Discarded, Kept),
    ( Discarded == []
    -> Survivors = Kept
    ;  delete_pure_literal_clauses(Kept, Survivors)
    ).

% Split Clauses into those with a pure literal and those without.
partition_pure([], _, [], []).
partition_pure([clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfClauses], AllClauses,
               [clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfDiscarded], Kept):-
    clause_has_pure_literal(Literals, AllClauses),
    !,
    partition_pure(RestOfClauses, AllClauses, RestOfDiscarded, Kept).
partition_pure([Clause|RestOfClauses], AllClauses, Discarded, [Clause|RestOfKept]):-
    partition_pure(RestOfClauses, AllClauses, Discarded, RestOfKept).

% Clauses from Candidates whose Id was asserted as a survivor_id.
select_survivors([], []).

select_survivors([clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfCandidates],
                 Survivors):-
    (  survivor_id(Id)
    -> Survivors = [clause(Id, Literals, Parents, Role, InferenceRule, Weight)|RestOfSurvivors],
       select_survivors(RestOfCandidates, RestOfSurvivors)
    ;  select_survivors(RestOfCandidates, Survivors)
    ).

% Kill database clauses whose Id isn't a survivor.
kill_non_survivors:-
    alive_clause(Id, _, _, _, _, _),
    \+ survivor_id(Id),
    kill(Id),
    fail.
kill_non_survivors.

% Run pure literal deletion to a fixed point over DatabaseClauses ++ PendingClauses,
% keep the surviving PendingClauses, kill any discarded DatabaseClauses in place.
prune_pure_literals(DatabaseClauses, PendingClauses, NewPendingClauses):-
    append(DatabaseClauses, PendingClauses, AllLiveClauses),
    findall(Id, member(clause(Id, _, _, _, _, _), AllLiveClauses), AllLiveIds),
    clear_survivor_ids,
    assert_survivor_ids(AllLiveIds),
    clean_orphaned_signatures,
    clear_survivor_ids,
    delete_pure_literal_clauses(AllLiveClauses, Survivors),
    findall(Id, member(clause(Id, _, _, _, _, _), Survivors), SurvivorIds),
    assert_survivor_ids(SurvivorIds),
    select_survivors(PendingClauses, NewPendingClauses),
    kill_non_survivors,
    clear_survivor_ids.
