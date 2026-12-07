:- module(equality, [do_superposition/2, do_equality_resolution/2, do_equality_factoring/2]).
:- use_module(prelude, [op(405, xfx, '=')]).
:- use_module(database, [alive_clause/6, next_id/1]).
:- use_module(terms, [literal_sign_atom/3]).
:- use_module(ordering, [literal_maximal/2, term_greater/2]).
%=======================================
% EQUALITY reasoning
%=======================================

% Pick a positive equation from Literals, in either orientation.
select_equation(Literals, Literal, LHS, RHS, RestOfLiterals):-
    select(Literal, Literals, RestOfLiterals),
    literal_sign_atom(Literal, pos, (A = B)),
    ( LHS = A, RHS = B
    ; LHS = B, RHS = A
    ).

% Replace one occurrence of Target in Term with Replacement, trying every
% subterm position on backtracking.
subterm_position(Term, Term, Replacement, Replacement):-
    \+ var(Term).

subterm_position(Term, Target, Replacement, NewTerm):-
    compound(Term),
    Term =.. [Name|Args],
    args_in_position(Args, Target, Replacement, NewArgs),
    NewTerm =.. [Name|NewArgs].

% subterm_position/4 applied to one argument of an argument list.
args_in_position([Arg|RestOfArgs], Target, Replacement, [NewArg|RestOfArgs]):-
    subterm_position(Arg, Target, Replacement, NewArg).

args_in_position([Arg|RestOfArgs], Target, Replacement, [Arg|RestOfNewArgs]):-
    args_in_position(RestOfArgs, Target, Replacement, RestOfNewArgs).

% subterm_position/4 specialised to an atom's own arguments.
literal_atom_position(Atom, Target, Replacement, NewAtom):-
    compound(Atom),
    Atom =.. [Name|Args],
    args_in_position(Args, Target, Replacement, NewArgs),
    NewAtom =.. [Name|NewArgs].

% Rewrite FromLHS to FromRHS at one position in IntoLiteral. Side/Other are
% the rewritten/other side of an equation literal, or none/none otherwise.
into_literal_rewrite(IntoLiteral, FromLHS, FromRHS, Side, Other, NewIntoLiteral):-
    literal_sign_atom(IntoLiteral, IntoSign, (T3 = T4)),
    !,
    ( subterm_position(T3, Target, FromRHS, NewT3),
      Side = T3, Other = T4,
      NewAtom = (NewT3 = T4)
    ; subterm_position(T4, Target, FromRHS, NewT4),
      Side = T4, Other = T3,
      NewAtom = (T3 = NewT4)
    ),
    Target = FromLHS,
    literal_sign_atom(NewIntoLiteral, IntoSign, NewAtom).

into_literal_rewrite(IntoLiteral, FromLHS, FromRHS, none, none, NewIntoLiteral):-
    literal_sign_atom(IntoLiteral, IntoSign, IntoAtom),
    literal_atom_position(IntoAtom, Target, FromRHS, NewAtom),
    Target = FromLHS,
    literal_sign_atom(NewIntoLiteral, IntoSign, NewAtom).

% Superposition: rewrite a subterm of an into-clause using a positive
% equation from a from-clause. The chosen clause is tried as each in turn.
do_superposition(clause(ChosenId, ChosenLiterals, _, _, _, _),
                 clause(Id, NewLiterals, [ChosenId, IntoId], plain, superposition, weight)):-
    select_equation(ChosenLiterals, FromEqLiteral, FromLHS, FromRHS, RestOfFromLiterals),
    alive_clause(IntoId, IntoLiterals, _, _, _, _),
    select(IntoLiteral, IntoLiterals, RestOfIntoLiterals),
    into_literal_rewrite(IntoLiteral, FromLHS, FromRHS, Side, Other, NewIntoLiteral),
    literal_maximal(FromEqLiteral, ChosenLiterals),
    \+ term_greater(FromRHS, FromLHS),
    literal_maximal(IntoLiteral, IntoLiterals),
    ( Side == none -> true ; \+ term_greater(Other, Side) ),
    append(RestOfFromLiterals, [NewIntoLiteral|RestOfIntoLiterals], NewLiterals),
    next_id(Id).

do_superposition(clause(ChosenId, ChosenLiterals, _, _, _, _),
                 clause(Id, NewLiterals, [FromId, ChosenId], plain, superposition, weight)):-
    alive_clause(FromId, FromLiterals, _, _, _, _),
    FromId \== ChosenId,
    select_equation(FromLiterals, FromEqLiteral, FromLHS, FromRHS, RestOfFromLiterals),
    select(IntoLiteral, ChosenLiterals, RestOfIntoLiterals),
    into_literal_rewrite(IntoLiteral, FromLHS, FromRHS, Side, Other, NewIntoLiteral),
    literal_maximal(FromEqLiteral, FromLiterals),
    \+ term_greater(FromRHS, FromLHS),
    literal_maximal(IntoLiteral, ChosenLiterals),
    ( Side == none -> true ; \+ term_greater(Other, Side) ),
    append(RestOfFromLiterals, [NewIntoLiteral|RestOfIntoLiterals], NewLiterals),
    next_id(Id).

% Equality resolution: T1 != T2 | C  ->  C, when T1 and T2 unify.
do_equality_resolution(clause(ChosenId, ChosenLiterals, _, _, _, _),
                       clause(Id, RestOfLiterals, [ChosenId], plain, equality_resolution, weight)):-
    select(Literal, ChosenLiterals, RestOfLiterals),
    literal_sign_atom(Literal, neg, (T1 = T2)),
    T1 = T2,
    literal_maximal(Literal, ChosenLiterals),
    next_id(Id).

% Equality factoring: T1=T2 | T3=T4 | C  ->  (T2!=T4 | T1=T2 | C), when T1 and T3 unify.
do_equality_factoring(clause(ChosenId, ChosenLiterals, _, _, _, _),
                      clause(Id, [NegatedT2T4, Literal1|RestOfLiterals], [ChosenId], plain, equality_factoring, weight)):-
    select_equation(ChosenLiterals, Literal1, T1, T2, RestAfterFirst),
    select_equation(RestAfterFirst, _Literal2, T3, T4, RestOfLiterals),
    T1 = T3,
    literal_maximal(Literal1, ChosenLiterals),
    literal_sign_atom(NegatedT2T4, neg, (T2 = T4)),
    next_id(Id).
