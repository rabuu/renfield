:- module(inference, [do_resolution/2, do_factoring/2]).
:- use_module(prelude, [op(410, fy, ~)]).
:- use_module(clauses, [alive_clause/6, next_id/1, opposite_sign_literal/2]).
%=======================================
% INFERENCE rules
%=======================================

do_resolution(clause(ChosenId, ChosenClauseLiterals, _, _, _, _),
              clause(Id, ResolvantLiterals, [ChosenId, CBUId], plain, resolution, weight)):-
    select(SelectedLiteral, ChosenClauseLiterals, RestOfChosenClauseLiterals),
    opposite_sign_literal(SelectedLiteral, NegatedSelectedLiteral),
    alive_clause(CBUId, CBUClauseLiterals, _, _, _, _),
    select(NegatedSelectedLiteral, CBUClauseLiterals, RestOfCBUClauseLiterals),
    append(RestOfChosenClauseLiterals, RestOfCBUClauseLiterals, ResolvantLiterals),
    next_id(Id).

is_negative(~ _).

same_sign(~ _, ~ _):-
    !.

same_sign(Literal1, Literal2):-
    \+ is_negative(Literal1),
    \+ is_negative(Literal2).

literal_atom(~ Atom, Atom):-
    !.

literal_atom(Atom, Atom).

do_factoring(clause(ChosenId, ChosenClauseLiterals, _, _, _, _),
             clause(Id, FactoredLiterals, [ChosenId], plain, factoring, weight)):-
    select(Literal1, ChosenClauseLiterals, RestAfterFirst),
    select(Literal2, RestAfterFirst, FactoredLiterals0),
    same_sign(Literal1, Literal2),
    literal_atom(Literal1, Atom1),
    literal_atom(Literal2, Atom2),
    Atom1 = Atom2,
    FactoredLiterals = [Literal1|FactoredLiterals0],
    next_id(Id).
