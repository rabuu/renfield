:- module(pruning, [delete_tautologies/2]).
:- use_module(clauses, [opposite_sign_literal/2]).
%=======================================
% PRUNING clauses that don't help
%=======================================

% A tautology contains a literal and its exact negation.
is_tautology(Literals):-
    member(Literal, Literals),
    opposite_sign_literal(Literal, Negated),
    member(OtherLiteral, Literals),
    OtherLiteral == Negated,
    !.

delete_tautologies([], []).

delete_tautologies([clause(_, Literals, _, _, _, _)|RestOfClauses], Survivors):-
    is_tautology(Literals),
    !,
    delete_tautologies(RestOfClauses, Survivors).

delete_tautologies([Clause|RestOfClauses], [Clause|RestOfSurvivors]):-
    delete_tautologies(RestOfClauses, RestOfSurvivors).
