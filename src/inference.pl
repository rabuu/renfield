:- module(inference, [do_inference/2]).
:- use_module(prelude, [cnf/3, op(410, fy, ~)]).
%=======================================
% INFERENCE rules and support
%=======================================

% Binary resolution. If you add binary factoring, enable theta-subsumption in
% subsumption.pl.
do_inference(cnf(_, ChosenClauseLiterals, _), cnf(resolvant, ResolvantLiterals, weight)):-
    select(SelectedLiteral, ChosenClauseLiterals, RestOfChosenClauseLiterals),
    opposite_sign_literal(SelectedLiteral, NegatedSelectedLiteral),
    cnf(_, CBUClauseLiterals, _),
    select(NegatedSelectedLiteral, CBUClauseLiterals, RestOfCBUClauseLiterals),
    append(RestOfChosenClauseLiterals, RestOfCBUClauseLiterals, ResolvantLiterals).

opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).
