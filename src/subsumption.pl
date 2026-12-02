:- module(subsumption, [introspective_subsumption/2, list_subsumption/3, database_forward_subsumption/2, database_backward_subsumption/1, clause_subsumed/2]).
:- use_module(clauses, [clause/7]).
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
    clause(Id, SubsumingLiterals, _, _, _, _, alive),
    clause_subsumed(SubsumedClause, clause(Id, SubsumingLiterals, _, _, _, _, alive)),
    !,
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, UnsubsumedClauses).

database_forward_subsumption([UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                             [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).

% Mark clauses in the database dead if they're subsumed by a member of
% SubsumingClauses. Never physically retracted -- Parents links into a dead
% clause must stay resolvable for proof reconstruction.
database_backward_subsumption(SubsumingClauses):-
    member(SubsumingClause, SubsumingClauses),
    clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight, alive),
    clause_subsumed(clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight, alive), SubsumingClause),
    retract(clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight, alive)),
    assertz(clause(Id, SubsumedLiterals, Parents, Role, InferenceRule, Weight, dead)),
    fail.
database_backward_subsumption(_).

% SubsumedLiterals is subsumed by SubsumingLiterals if every literal of the
% latter unifies with one in the former. numbervars + double-negation avoids
% leaking bindings from the check.
clause_subsumed(clause(_, SubsumedLiterals, _, _, _, _, _), clause(_, SubsumingLiterals, _, _, _, _, _)):-
    \+ \+ (
              numbervars(SubsumedLiterals, 0, _),
              all_atp_literals(SubsumingLiterals, SubsumedLiterals)).

all_atp_literals([], _).
all_atp_literals([FirstLiteral|RestOfSubsumingLiterals], SubsumedLiterals):-
    member(FirstLiteral, SubsumedLiterals),
    all_atp_literals(RestOfSubsumingLiterals, SubsumedLiterals).

% Uncomment if you have built-in equality reasoning, so that s = t also
% subsumes/is subsumed via t = s.
%all_atp_literals([(LHS = RHS)|RestOfSubsumingLiterals],SubsumedLiterals):-
%    member((RHS = LHS),SubsumedLiterals),
%    all_atp_literals(RestOfSubsumingLiterals,SubsumedLiterals).
%
%all_atp_literals([~(LHS = RHS)|RestOfSubsumingLiterals],SubsumedLiterals):-
%    member(~(RHS = LHS),SubsumedLiterals),
%    all_atp_literals(RestOfSubsumingLiterals,SubsumedLiterals).
