% Redeclare the `~` prefix op from operators.pl (no-op)
:- op(410, fy, ~).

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
