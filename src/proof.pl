:- module(proof, [reconstruct_proof/2, write_proof_step/1]).
:- use_module(clauses, [clause/7]).
%=======================================
% PROOF reconstruction and TPTP output
%=======================================

reconstruct_proof(EmptyClause, ProofSteps):-
    EmptyClause = clause(EmptyClauseId, _, Parents, _, _, _, _),
    ancestor_ids_list(Parents, [EmptyClauseId], SeenIds),
    exclude(==(EmptyClauseId), SeenIds, AncestorIds),
    sort(AncestorIds, SortedIds),
    maplist(fetch_clause, SortedIds, AncestorSteps),
    append(AncestorSteps, [EmptyClause], ProofSteps).

ancestor_ids(Id, SeenSoFar, SeenSoFar):-
    memberchk(Id, SeenSoFar),
    !.
ancestor_ids(Id, SeenSoFar, AllIds):-
    clause(Id, _, Parents, _, _, _, _),
    ancestor_ids_list(Parents, [Id|SeenSoFar], AllIds).

ancestor_ids_list([], Seen, Seen).
ancestor_ids_list([Id|RestOfIds], SeenSoFar, AllIds):-
    ancestor_ids(Id, SeenSoFar, SeenAfterId),
    ancestor_ids_list(RestOfIds, SeenAfterId, AllIds).

fetch_clause(Id, clause(Id, Literals, Parents, Role, InferenceRule, Weight, Alive)):-
    clause(Id, Literals, Parents, Role, InferenceRule, Weight, Alive).

write_proof_step(clause(Id, Literals, Parents, Role, InferenceRule, _, _)):-
    numbervars(Literals, 0, _),
    format("cnf(~w, ~w, ", [Id, Role]),
    write_literals(Literals),
    write_annotation(InferenceRule, Parents),
    write(")."), nl.

% Input clauses (InferenceRule == none, Parents == []) have no inference step to annotate.
write_annotation(none, []):-
    !.

write_annotation(InferenceRule, Parents):-
    format(", inference(~w, [status(thm)], ~w)", [InferenceRule, Parents]).

write_literals([]):-
    !,
    write('$false').

write_literals([Literal]):-
    !,
    write_term(Literal, [numbervars(true)]).

write_literals(Literals):-
    write('('),
    write_disjunction(Literals),
    write(')').

write_disjunction([Literal]):-
    !,
    write_term(Literal, [numbervars(true)]).

write_disjunction([Literal|RestOfLiterals]):-
    write_term(Literal, [numbervars(true)]),
    write(' | '),
    write_disjunction(RestOfLiterals).
