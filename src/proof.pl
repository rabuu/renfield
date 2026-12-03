:- module(proof, [reconstruct_proof/2, write_proof_step/1]).
:- use_module(database, [clause/6, input_name/2]).
:- use_module(terms, [literal_sign_atom/3]).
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

fetch_clause(Id, clause(Id, Literals, Parents, Role, InferenceRule, Weight)):-
    clause(Id, Literals, Parents, Role, InferenceRule, Weight).

write_proof_step(clause(Id, Literals, Parents, Role, InferenceRule, _)):-
    numbervars(Literals, 0, _),
    display_name(Id, DisplayId),
    format("cnf(~w, ~w, ", [DisplayId, Role]),
    write_literals(Literals),
    write_annotation(InferenceRule, Parents),
    format(").~n").

% Input clauses (InferenceRule == none, Parents == []) have no inference step to annotate.
write_annotation(none, []):-
    !.

write_annotation(InferenceRule, Parents):-
    maplist(display_name, Parents, DisplayParents),
    format(", inference(~w, [status(thm)], ~w)", [InferenceRule, DisplayParents]).

% An input clause's original TPTP name, if it has one; its internal Id otherwise.
display_name(Id, Name):-
    input_name(Id, Name),
    !.

display_name(Id, Id).

write_literals([]):-
    !,
    write('$false').

write_literals([Literal]):-
    !,
    write_literal(Literal).

write_literals(Literals):-
    write('('),
    write_disjunction(Literals),
    write(')').

write_disjunction([Literal]):-
    !,
    write_literal(Literal).

write_disjunction([Literal|RestOfLiterals]):-
    write_literal(Literal),
    write(' | '),
    write_disjunction(RestOfLiterals).

% TPTP has no `~(S = T)` syntax -- negated equality must print as `S != T`.
write_literal(Literal):-
    literal_sign_atom(Literal, neg, (LHS = RHS)),
    !,
    write_term(LHS, [numbervars(true)]),
    write(' != '),
    write_term(RHS, [numbervars(true)]).

write_literal(Literal):-
    write_term(Literal, [numbervars(true)]).
