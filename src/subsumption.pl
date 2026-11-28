%==================================================================================================
%----Subsumption code
%==================================================================================================
%--------------------------------------------------------------------------------------------------
%----Do subsumption among a list of clauses
introspective_subsumption([], []).

%----First clause is subsumed by later ones
introspective_subsumption([FirstClause|RestOfClauses], UnsubsumedClauses):-
    list_subsumption(RestOfClauses, [FirstClause], []),
    !,
    introspective_subsumption(RestOfClauses, UnsubsumedClauses).

%----Keep first clause, doing backward subsumption on the others
introspective_subsumption([FirstClause|RestOfClauses], [FirstClause|RestOfUnsubsumedClauses]):-
    list_subsumption([FirstClause], RestOfClauses, UnsubsumedRestOfClauses),
    introspective_subsumption(UnsubsumedRestOfClauses, RestOfUnsubsumedClauses).
%--------------------------------------------------------------------------------------------------
%----Delete members of the 2nd list which are subsumed by members of the first list
list_subsumption(_, [], []).

%----Clause is subsumed, so throw it away. Bit of sneaky optimisation here, moving the subuming
%----clause to the front so it is used first next time.
list_subsumption(SubsumingClauses, [SubsumedClause|RestOfPotentiallySubsumedClauses],
                 UnsubsumedClauses):-
    select(SubsumingClause, SubsumingClauses, OtherSubsumingClauses),
    cnf_subsumed(SubsumedClause, SubsumingClause),
    !,
    list_subsumption([SubsumingClause|OtherSubsumingClauses], RestOfPotentiallySubsumedClauses,
                     UnsubsumedClauses).

%----Not subsumed, so keep it
list_subsumption(SubsumingClauses, [UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                 [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    list_subsumption(SubsumingClauses, RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).
%--------------------------------------------------------------------------------------------------
%----Check if the clause is subsumed by a member database
database_forward_subsumption([], []).

%----Clause is subsumed by a database clause
database_forward_subsumption([SubsumedClause|RestOfPotentiallySubsumedClauses], UnsubsumedClauses):-
    cnf(Name, SubsumingLiterals, _),
    cnf_subsumed(SubsumedClause, cnf(Name, SubsumingLiterals, _)),
    !,
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, UnsubsumedClauses).

database_forward_subsumption([UnsubsumedClause|RestOfPotentiallySubsumedClauses],
                             [UnsubsumedClause|RestOfUnsubsumedClauses]):-
    database_forward_subsumption(RestOfPotentiallySubsumedClauses, RestOfUnsubsumedClauses).
%--------------------------------------------------------------------------------------------------
%----Delete subsumed clauses from the database
database_backward_subsumption(SubsumingClauses):-
    %----Select a subsuming clause from the new clauses and a subsumed clause from the database.
    member(SubsumingClause, SubsumingClauses),
    cnf(Name, SubsumedLiterals, Weight),
    %----If not subsumed then backtrack for the next one
    cnf_subsumed(cnf(Name, SubsumedLiterals, Weight), SubsumingClause),
    %----If subsumed then retract and backtrack for the next one
    retract(cnf(Name, SubsumedLiterals, Weight)),
    fail.

%----When no more can be removed, just succeed
database_backward_subsumption(_).
%--------------------------------------------------------------------------------------------------
%----Others are two clauses.
cnf_subsumed(cnf(_, SubsumedLiterals, _), cnf(_, SubsumingLiterals, _)):-
    %----Enforce theta rule for length
%    length(SubsumedLiterals,SubsumedLength),
%    length(SubsumingLiterals,SubsumingLength),
%    SubsumedLength >= SubsumingLength,
%----Put in a verify to avoid instantiation
    \+ \+ (
              numbervars(SubsumedLiterals, 0, _),
              all_atp_literals(SubsumingLiterals, SubsumedLiterals)).
%--------------------------------------------------------------------------------------------------
%----Check that all the literals in the subsuming list are literals in the subsumed list
all_atp_literals([], _).

all_atp_literals([FirstLiteral|RestOfSubsumingLiterals], SubsumedLiterals):-
    member(FirstLiteral, SubsumedLiterals),
    all_atp_literals(RestOfSubsumingLiterals, SubsumedLiterals).

%----Uncomment these if you have built in equality reasoning
%all_atp_literals([(LHS = RHS)|RestOfSubsumingLiterals],SubsumedLiterals):-
%    member((RHS = LHS),SubsumedLiterals),
%    all_atp_literals(RestOfSubsumingLiterals,SubsumedLiterals).
%
%all_atp_literals([~(LHS = RHS)|RestOfSubsumingLiterals],SubsumedLiterals):-
%    member(~(RHS = LHS),SubsumedLiterals),
%    all_atp_literals(RestOfSubsumingLiterals,SubsumedLiterals).
