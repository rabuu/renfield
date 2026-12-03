:- module(preparation, [prepare_clauses/2]).
:- use_module(ordering, [clause_weight/2]).
%===================================================
% PREPARATION of freshly created/rewritten clauses
%===================================================

prepare_clauses([], []).

prepare_clauses([Clause|RestOfClauses], [PreparedClause|RestOfPrepared]):-
    prepare_clause(Clause, PreparedClause),
    prepare_clauses(RestOfClauses, RestOfPrepared).

prepare_clause(clause(Id, Literals, Parents, Role, InferenceRule, _),
               clause(Id, DedupedLiterals, Parents, Role, InferenceRule, Weight)):-
    dedup_literals(Literals, DedupedLiterals),
    clause_weight(DedupedLiterals, Weight).

% Remove duplicate literals, keeping the first occurrence of each.
dedup_literals([], []).

dedup_literals([Literal|RestOfLiterals], [Literal|RestOfDeduped]):-
    exclude(==(Literal), RestOfLiterals, RestWithoutDuplicates),
    dedup_literals(RestWithoutDuplicates, RestOfDeduped).
