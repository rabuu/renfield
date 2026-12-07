:- module(terms, [opposite_sign_literal/2, literal_sign_atom/3, literal_is_equality/1, literal_key/2, clause_keys/2]).
:- use_module(prelude, [op(410, fy, ~)]).
%=======================================
% TERM HELPERS
%=======================================

% Flip a literal's sign.
opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).

% Decompose a literal into its sign (pos/neg) and underlying atom.
literal_sign_atom(~ Atom, neg, Atom):-
    !.

literal_sign_atom(Atom, pos, Atom).

% True if the literal's atom is an equation.
literal_is_equality(~ Atom):-
    !,
    functor(Atom, '=', 2).

literal_is_equality(Atom):-
    functor(Atom, '=', 2).

% Key of a literal: its sign, predicate symbol and arity, as one atom.
literal_key(Literal, Key):-
    literal_sign_atom(Literal, Sign, Atom),
    nonvar(Atom),
    functor(Atom, Name, Arity),
    atomic_list_concat([Sign, Name, Arity], '/', Key).

% Sorted, duplicate-free set of a clause's literal keys.
clause_keys(Literals, Keys):-
    literal_key_list(Literals, RawKeys),
    sort(RawKeys, Keys).

% literal_key/2 mapped over a list.
literal_key_list([], []).
literal_key_list([Literal|RestOfLiterals], [Key|RestOfKeys]):-
    literal_key(Literal, Key),
    literal_key_list(RestOfLiterals, RestOfKeys).
