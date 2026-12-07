:- module(preparation, [prepare_clauses/2]).
:- use_module(ordering, [clause_weight/2]).
:- use_module(terms, [clause_keys/2, literal_sign_atom/3]).
:- use_module(database, [assert_clause_signature/4]).
%===================================================
% PREPARATION of freshly created/rewritten clauses
%===================================================

% prepare_clause/2 mapped over a list.
prepare_clauses([], []).

prepare_clauses([Clause|RestOfClauses], [PreparedClause|RestOfPrepared]):-
    prepare_clause(Clause, PreparedClause),
    prepare_clauses(RestOfClauses, RestOfPrepared).

% Guard against a malformed/unbound clause reaching ToBeUsed or the database.
prepare_clause(Clause, _):-
    \+ ( Clause = clause(_, Literals, _, _, _, _), is_list(Literals) ),
    !,
    throw(error(type_error(prepared_clause, Clause), prepare_clause/2)).

% Dedup a clause's literals and record its weight and signature.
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
    exclude(literal_duplicate(Literal), RestOfLiterals, RestWithoutDuplicates),
    dedup_literals(RestWithoutDuplicates, RestOfDeduped).

% True if the two literals are the same, up to equality's symmetry.
literal_duplicate(Literal1, Literal2):-
    Literal1 == Literal2,
    !.

literal_duplicate(Literal1, Literal2):-
    literal_sign_atom(Literal1, Sign, (LHS1 = RHS1)),
    literal_sign_atom(Literal2, Sign, (LHS2 = RHS2)),
    LHS1 == RHS2,
    RHS1 == LHS2.
