:- module(terms, [opposite_sign_literal/2, literal_sign_atom/3, literal_is_equality/1]).
:- use_module(prelude, [op(410, fy, ~)]).
%=======================================
% TERM HELPERS
%=======================================

opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).

% Decompose a literal into its sign (pos/neg) and underlying atom.
literal_sign_atom(~ Atom, neg, Atom):-
    !.

literal_sign_atom(Atom, pos, Atom).

literal_is_equality(~ Atom):-
    !,
    functor(Atom, '=', 2).

literal_is_equality(Atom):-
    functor(Atom, '=', 2).
