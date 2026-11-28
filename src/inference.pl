%==================================================================================================
%----Inference rules and support
%==================================================================================================
%--------------------------------------------------------------------------------------------------
%----Binary resolution inference
do_inference(cnf(_, ChosenClauseLiterals, _), cnf(resolvant, ResolvantLiterals, weight)):-
    %----Select literal from first parent clause
    select(SelectedLiteral, ChosenClauseLiterals, RestOfChosenClauseLiterals),
    %----Make opposite sign literal required for other parent
    opposite_sign_literal(SelectedLiteral, NegatedSelectedLiteral),
    %----Look for other parent in database
    cnf(_, CBUClauseLiterals, _),
    %----Select literal of opposite sign that unifies, from the second parent
    select(NegatedSelectedLiteral, CBUClauseLiterals, RestOfCBUClauseLiterals),
    %----Collect the leftover literals
    append(RestOfChosenClauseLiterals, RestOfCBUClauseLiterals, ResolvantLiterals).

%----If you add binary factoring, you need to enable theta-subsumption below
%--------------------------------------------------------------------------------------------------
%-----Make a literal of opposite sign
opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).
