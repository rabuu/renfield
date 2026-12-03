:- module(inference, [do_resolution/2, do_factoring/2]).
:- use_module(prelude, [op(410, fy, ~)]).
:- use_module(database, [alive_clause/6, next_id/1]).
:- use_module(terms, [opposite_sign_literal/2, literal_sign_atom/3, literal_is_equality/1]).
:- use_module(ordering, [literal_maximal/2]).
%=======================================
% INFERENCE rules
%=======================================

% Ordered resolution using KBO.
do_resolution(clause(ChosenId, ChosenClauseLiterals, _, _, _, _),
              clause(Id, ResolvantLiterals, [ChosenId, CBUId], plain, resolution, weight)):-
    select(SelectedLiteral, ChosenClauseLiterals, RestOfChosenClauseLiterals),
    \+ literal_is_equality(SelectedLiteral),
    opposite_sign_literal(SelectedLiteral, NegatedSelectedLiteral),
    alive_clause(CBUId, CBUClauseLiterals, _, _, _, _),
    select(NegatedSelectedLiteral, CBUClauseLiterals, RestOfCBUClauseLiterals),
    literal_maximal(SelectedLiteral, ChosenClauseLiterals),
    literal_maximal(NegatedSelectedLiteral, CBUClauseLiterals),
    append(RestOfChosenClauseLiterals, RestOfCBUClauseLiterals, ResolvantLiterals),
    next_id(Id).

% Ordered factoring using KBO.
do_factoring(clause(ChosenId, ChosenClauseLiterals, _, _, _, _),
             clause(Id, FactoredLiterals, [ChosenId], plain, factoring, weight)):-
    select(Literal1, ChosenClauseLiterals, RestAfterFirst),
    select(Literal2, RestAfterFirst, FactoredLiterals0),
    literal_sign_atom(Literal1, Sign1, Atom1),
    literal_sign_atom(Literal2, Sign2, Atom2),
    Sign1 == Sign2,
    Atom1 = Atom2,
    literal_maximal(Literal1, ChosenClauseLiterals),
    literal_maximal(Literal2, ChosenClauseLiterals),
    FactoredLiterals = [Literal1|FactoredLiterals0],
    next_id(Id).
