:- module(proof, [reconstruct_proof/2, write_proof_step/1]).
:- use_module(clauses, [clause/6]).
%=======================================
% PROOF reconstruction and TPTP output
%=======================================

reconstruct_proof(EmptyClause, ProofSteps):-
    EmptyClause = clause(EmptyClauseId, _, Parents, _, _, _),
    ancestor_ids_list(Parents, [EmptyClauseId], SeenIds),
    exclude(==(EmptyClauseId), SeenIds, AncestorIds),
    sort(AncestorIds, SortedIds),
    maplist(fetch_clause, SortedIds, AncestorSteps),
    append(AncestorSteps, [EmptyClause], ProofSteps).

ancestor_ids(Id, SeenSoFar, SeenSoFar):-
    memberchk(Id, SeenSoFar),
    !.
ancestor_ids(Id, SeenSoFar, AllIds):-
    clause(Id, _, Parents, _, _, _),
    ancestor_ids_list(Parents, [Id|SeenSoFar], AllIds).

ancestor_ids_list([], Seen, Seen).
ancestor_ids_list([Id|RestOfIds], SeenSoFar, AllIds):-
    ancestor_ids(Id, SeenSoFar, SeenAfterId),
    ancestor_ids_list(RestOfIds, SeenAfterId, AllIds).

fetch_clause(Id, clause(Id, Literals, Parents, Rule, Weight, Alive)):-
    clause(Id, Literals, Parents, Rule, Weight, Alive).

% TODO: resolution is hardcoded right now as only possible inference step
write_proof_step(clause(Id, Literals, Parents, Role, _, _)):-
    numbervars(Literals, 0, _),
    format("cnf(~w, ~w, ", [Id, Role]),
    write_literals(Literals),
    write_annotation(Parents),
    write(")."), nl.

% Input clauses (Parents == []) have no inference step to annotate.
write_annotation([]):-
    !.
write_annotation(Parents):-
    format(", inference(resolution, [status(thm)], ~w)", [Parents]).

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
