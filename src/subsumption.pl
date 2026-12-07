:- module(subsumption, [introspective_subsumption/2, list_subsumption/3, database_forward_subsumption/2, database_backward_subsumption/1, clause_subsumed/2]).
:- use_module(database, [clause/6, alive_clause/6, kill/1, clause_signature/4]).
%=======================================
% SUBSUMPTION
%=======================================

% Remove subsumed clauses from a list, checking clauses against each other.
introspective_subsumption([], []).

introspective_subsumption([FirstClause|RestOfClauses], UnsubsumedClauses):-
    list_subsumption(RestOfClauses, [FirstClause], []),
    !,
    introspective_subsumption(RestOfClauses, UnsubsumedClauses).

introspective_subsumption([FirstClause|RestOfClauses], [FirstClause|RestOfUnsubsumedClauses]):-
    list_subsumption([FirstClause], RestOfClauses, UnsubsumedRestOfClauses),
    introspective_subsumption(UnsubsumedRestOfClauses, RestOfUnsubsumedClauses).

% Delete members of the 2nd list that are subsumed by members of the first list.
list_subsumption(_, [], []).

% Subsumed: throw it away, and move the subsuming clause to the front so it's
% tried first next time.
list_subsumption(SubsumingClauses, [SubsumedClause|RestOfPotentiallySubsumedClauses],
                 UnsubsumedClauses):-
    member(SubsumingClause, SubsumingClauses),
    clause_subsumed(SubsumedClause, SubsumingClause),
    !,
    SubsumingClause = clause(SubsumingId, _, _, _, _, _),
    remove_clause_by_id(SubsumingId, SubsumingClauses, OtherSubsumingClauses),
    list_subsumption([SubsumingClause|OtherSubsumingClauses], RestOfPotentiallySubsumedClauses,
                     UnsubsumedClauses).

list_subsumption(SubsumingClauses, [UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                 [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    list_subsumption(SubsumingClauses, RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).

% Remove the clause with the given Id from the list, order preserved.
remove_clause_by_id(Id, [clause(CId, Literals, Parents, Role, InferenceRule, Weight)|RestOfClauses], Rest):-
    (  CId == Id
    -> Rest = RestOfClauses
    ;  Rest = [clause(CId, Literals, Parents, Role, InferenceRule, Weight)|RestWithoutClause],
       remove_clause_by_id(Id, RestOfClauses, RestWithoutClause)
    ).

% Check whether a clause is subsumed by one already in the database.
database_forward_subsumption([], []).

database_forward_subsumption([SubsumedClause|RestOfPotentiallySubsumedClauses], UnsubsumedClauses):-
    alive_clause(Id, SubsumingLiterals, _, _, _, SubsumingWeight),
    clause_subsumed(SubsumedClause, clause(Id, SubsumingLiterals, _, _, _, SubsumingWeight)),
    !,
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, UnsubsumedClauses).

database_forward_subsumption([UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                             [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).

% Kill clauses in the database that are subsumed by a member of SubsumingClauses.
database_backward_subsumption(SubsumingClauses):-
    member(SubsumingClause, SubsumingClauses),
    alive_clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight),
    clause_subsumed(clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight), SubsumingClause),
    kill(Id),
    fail.
database_backward_subsumption(_).

% Theta-subsumption: every literal of the subsuming clause occurs in the
% subsumed one, which must have no fewer literals or weight.
clause_subsumed(clause(SubsumedId, SubsumedLiterals, _, _, _, SubsumedWeight),
                clause(SubsumingId, SubsumingLiterals, _, _, _, SubsumingWeight)):-
    length(SubsumingLiterals, SubsumingCount),
    length(SubsumedLiterals, SubsumedCount),
    SubsumingCount =< SubsumedCount,
    SubsumingWeight =< SubsumedWeight,
    keys_compatible(SubsumingId, SubsumedId),
    \+ \+ (
              numbervars(SubsumedLiterals, 0, _),
              all_atp_literals(SubsumingLiterals, SubsumedLiterals)).

% Pre-filter for theta-subsumption: the subsuming clause's literal keys
% must be a subset of the subsumed clause's.
keys_compatible(SubsumingId, SubsumedId):-
    (  clause_signature(SubsumingId, SubsumingKeys, _, _),
       clause_signature(SubsumedId, SubsumedKeys, _, _)
    -> keys_subset(SubsumingKeys, SubsumedKeys)
    ;  true
    ).

% Subset test for two sorted, duplicate-free lists.
keys_subset([], _).
keys_subset([Key|RestOfKeys], [OtherKey|RestOfOtherKeys]):-
    compare(Order, Key, OtherKey),
    (  Order == (=)
    -> keys_subset(RestOfKeys, RestOfOtherKeys)
    ;  Order == (>)
    -> keys_subset([Key|RestOfKeys], RestOfOtherKeys)
    ;  fail
    ).

% True if every literal of the first list occurs in the second.
all_atp_literals([], _).

all_atp_literals([FirstLiteral|RestOfSubsumingLiterals], SubsumedLiterals):-
    member(FirstLiteral, SubsumedLiterals),
    all_atp_literals(RestOfSubsumingLiterals, SubsumedLiterals).

% Equality is symmetric, so s = t also subsumes/is subsumed via t = s.
all_atp_literals([(LHS = RHS)|RestOfSubsumingLiterals], SubsumedLiterals):-
    member((RHS = LHS), SubsumedLiterals),
    all_atp_literals(RestOfSubsumingLiterals, SubsumedLiterals).

all_atp_literals([~(LHS = RHS)|RestOfSubsumingLiterals], SubsumedLiterals):-
    member(~(RHS = LHS), SubsumedLiterals),
    all_atp_literals(RestOfSubsumingLiterals, SubsumedLiterals).
