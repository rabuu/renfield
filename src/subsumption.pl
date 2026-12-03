:- module(subsumption, [introspective_subsumption/2, list_subsumption/3, database_forward_subsumption/2, database_backward_subsumption/1, clause_subsumed/2]).
:- use_module(database, [clause/6, alive_clause/6, kill/1]).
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
    select(SubsumingClause, SubsumingClauses, OtherSubsumingClauses),
    clause_subsumed(SubsumedClause, SubsumingClause),
    !,
    list_subsumption([SubsumingClause|OtherSubsumingClauses], RestOfPotentiallySubsumedClauses,
                     UnsubsumedClauses).

list_subsumption(SubsumingClauses, [UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                 [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    list_subsumption(SubsumingClauses, RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).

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

% Kill clauses in the database that are subsumed by a member of
% SubsumingClauses. Only the alive/1 flag is retracted -- the clause fact
% itself is never touched, so Parents links into it stay resolvable for
% proof reconstruction.
database_backward_subsumption(SubsumingClauses):-
    member(SubsumingClause, SubsumingClauses),
    alive_clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight),
    clause_subsumed(clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight), SubsumingClause),
    kill(Id),
    fail.
database_backward_subsumption(_).

% theta-subsumption, restricting that the subsuming clause cannot have more
% literals or weight. Both clauses' Weight (field 6) are trusted as-is --
% every clause reaching here has gone through prepare_clauses/2, which
% keeps Weight == clause_weight(Literals) by construction (preparation.pl).
clause_subsumed(clause(_, SubsumedLiterals, _, _, _, SubsumedWeight),
                clause(_, SubsumingLiterals, _, _, _, SubsumingWeight)):-
    length(SubsumingLiterals, SubsumingCount),
    length(SubsumedLiterals, SubsumedCount),
    SubsumingCount =< SubsumedCount,
    SubsumingWeight =< SubsumedWeight,
    \+ \+ (
              numbervars(SubsumedLiterals, 0, _),
              all_atp_literals(SubsumingLiterals, SubsumedLiterals)).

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
