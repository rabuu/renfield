:- module(subsumption, [introspective_subsumption/2, list_subsumption/3, database_forward_subsumption/2, database_backward_subsumption/1, cnf_subsumed/2]).
:- use_module(prelude, [cnf/3]).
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
    cnf_subsumed(SubsumedClause, SubsumingClause),
    !,
    list_subsumption([SubsumingClause|OtherSubsumingClauses], RestOfPotentiallySubsumedClauses,
                     UnsubsumedClauses).

list_subsumption(SubsumingClauses, [UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                 [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    list_subsumption(SubsumingClauses, RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).

% Check whether a clause is subsumed by one already in the database.
database_forward_subsumption([], []).

database_forward_subsumption([SubsumedClause|RestOfPotentiallySubsumedClauses], UnsubsumedClauses):-
    cnf(Name, SubsumingLiterals, _),
    cnf_subsumed(SubsumedClause, cnf(Name, SubsumingLiterals, _)),
    !,
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, UnsubsumedClauses).

database_forward_subsumption([UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                             [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).

% Delete clauses from the database that are subsumed by a member of SubsumingClauses.
database_backward_subsumption(SubsumingClauses):-
    member(SubsumingClause, SubsumingClauses),
    cnf(Name, SubsumedLiterals, Weight),
    cnf_subsumed(cnf(Name, SubsumedLiterals, Weight), SubsumingClause),
    retract(cnf(Name, SubsumedLiterals, Weight)),
    fail.
database_backward_subsumption(_).

% SubsumedLiterals is subsumed by SubsumingLiterals if every literal of the
% latter unifies with one in the former. numbervars + double-negation avoids
% leaking bindings from the check.
cnf_subsumed(cnf(_, SubsumedLiterals, _), cnf(_, SubsumingLiterals, _)):-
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
