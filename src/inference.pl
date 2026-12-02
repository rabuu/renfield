:- module(inference, [do_inference/2]).
:- use_module(prelude, [op(410, fy, ~)]).
:- use_module(clauses, [clause/6, next_id/1]).
%=======================================
% INFERENCE rules and support
%=======================================

% Binary resolution. If you add binary factoring, enable theta-subsumption in
% subsumption.pl.
do_inference(clause(ChosenId, ChosenClauseLiterals, _, _, _, _),
             clause(Id, ResolvantLiterals, [ChosenId, CBUId], plain, weight, alive)):-
    select(SelectedLiteral, ChosenClauseLiterals, RestOfChosenClauseLiterals),
    opposite_sign_literal(SelectedLiteral, NegatedSelectedLiteral),
    clause(CBUId, CBUClauseLiterals, _, _, _, alive),
    select(NegatedSelectedLiteral, CBUClauseLiterals, RestOfCBUClauseLiterals),
    append(RestOfChosenClauseLiterals, RestOfCBUClauseLiterals, ResolvantLiterals),
    next_id(Id).

opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).
