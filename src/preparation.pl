:- module(preparation, [prepare_clauses/2]).
:- use_module(ordering, [clause_weight/2]).
:- use_module(terms, [clause_keys/2]).
:- use_module(database, [assert_clause_signature/4]).
%===================================================
% PREPARATION of freshly created/rewritten clauses
%===================================================

prepare_clauses([], []).

prepare_clauses([Clause|RestOfClauses], [PreparedClause|RestOfPrepared]):-
    prepare_clause(Clause, PreparedClause),
    prepare_clauses(RestOfClauses, RestOfPrepared).

% Guard against a malformed/unbound clause reaching ToBeUsed or the database.
prepare_clause(Clause, _):-
    \+ ( Clause = clause(_, Literals, _, _, _, _), is_list(Literals) ),
    !,
    throw(error(type_error(prepared_clause, Clause), prepare_clause/2)).

prepare_clause(clause(Id, Literals, Parents, Role, InferenceRule, _),
               clause(Id, DedupedLiterals, Parents, Role, InferenceRule, Weight)):-
    dedup_literals(Literals, DedupedLiterals),
    clause_weight(DedupedLiterals, Weight),
    ( clause_keys(DedupedLiterals, Keys)
    -> length(DedupedLiterals, LiteralCount),
       assert_clause_signature(Id, Keys, LiteralCount, Weight)
    ;  true
    ).

% Remove duplicate literals, keeping the first occurrence of each.
dedup_literals([], []).

dedup_literals([Literal|RestOfLiterals], [Literal|RestOfDeduped]):-
    exclude(==(Literal), RestOfLiterals, RestWithoutDuplicates),
    dedup_literals(RestWithoutDuplicates, RestOfDeduped).
