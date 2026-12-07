:- module(loop, [prove/2]).
:- use_module(library(time)).
:- use_module(database, [alive_clause/6, assert_clause/1, retract_all_clauses/0, reset_ids/0, reset_equality_present/0]).
:- use_module(reader, [read_cnfs_from_file/2]).
:- use_module(inference, [do_resolution/2, do_factoring/2]).
:- use_module(equality, [do_superposition/2, do_equality_resolution/2, do_equality_factoring/2]).
:- use_module(pruning, [delete_tautologies/2, prune_pure_literals/3]).
:- use_module(subsumption, [introspective_subsumption/2, database_forward_subsumption/2, database_backward_subsumption/1, clause_subsumed/2]).
:- use_module(proof, [reconstruct_proof/2, write_proof_step/1]).
:- use_module(preparation, [prepare_clauses/2]).
:- use_module(heuristics, [select_given/4]).
:- use_module(ur, [ur_resolution_clauses/2]).
%=======================================
% ANL LOOP driver
%=======================================

% Entry point: read clauses from FileName and run the ANL loop.
prove(FileName, TimeLimit):-
    format("%--------------------------------------------------------~n"),
    format("% Renfield running on ~w (time limit ~ws)~n", [FileName, TimeLimit]),
    StartTime is cputime,
    call_with_time_limit(
        TimeLimit,
        catch(( initialise_deduction(FileName, ToBeUsed),
                atp_loop(ToBeUsed, 0, Loops, SZSResult, Refutation)
              ), SWIError,
              (swi_error_to_SZS(SWIError, SZSError), SZSResult = SZSError, Refutation = none, Loops = unknown))
    ),
    EndTime is cputime,
    CPUTime is EndTime - StartTime,
    format("% SZS status ~w for ~w : CPU = ~w; Loops = ~w~n", [SZSResult, FileName, CPUTime, Loops]),
    ( SZSResult == 'Unsatisfiable'
    -> ( format("% SZS output start Refutation for ~w~n", [FileName]),
         forall(member(ProofStep, Refutation), write_proof_step(ProofStep)),
         format("% SZS output end Refutation for ~w~n", [FileName])
       ) ;
      true
    ),
    format("%--------------------------------------------------------~n"),
    !.

% Map an SWI exception to its SZS status.
swi_error_to_SZS(time_limit_exceeded, 'Timeout'):-
    !.
swi_error_to_SZS(error(resource_error(_), _), 'ResourceOut'):-
    !.
swi_error_to_SZS(Error, 'Error'):-
    print_message(error, Error).

% ANL LOOP:
%
% Do tautology deletion, introspective subsumption, pure literal deletion
% Let CanBeUsed = {}
% Let ToBeUsed = Input clauses
% While Refutation not found && ToBeUsed not empty
%     Select the ChosenClause from ToBeUsed
%     Move the ChosenClause to CanBeUsed
%     Infer all possible clauses using the ChosenClause and other clauses from CanBeUsed.
%     Do tautology deletion, introspective subsumption on the inferred clauses
%     Do forward subsumption on the inferred clauses
%     Do backward subsumption from the inferred clauses
%     If an inferred clause subsumed the ChosenClause then
%         Discard all other inferred clauses
%     Do pure literal deletion on all clauses
%     Add the remaining inferred clauses to ToBeUsed

% Read a problem file and simplify it into the initial ToBeUsed set.
initialise_deduction(FileName, ProblemClauses):-
    retract_all_clauses,
    reset_ids,
    reset_equality_present,
    read_cnfs_from_file(FileName, RawClauses),
    prepare_clauses(RawClauses, PreparedClauses),
    delete_tautologies(PreparedClauses, DeTautologised),
    introspective_subsumption(DeTautologised, Unsubsumed),
    prune_pure_literals([], Unsubsumed, ProblemClauses).

% A proof has been found.
atp_loop(ToBeUsed, Loops, Loops, 'Unsatisfiable', Refutation):-
    member(EmptyClause, ToBeUsed),
    EmptyClause = clause(_, [], _, _, _, _),
    !,
    ( reconstruct_proof(EmptyClause, Refutation)
    -> true
    ;  Refutation = [EmptyClause]
    ).

% No proof can be found.
atp_loop([], Loops, Loops, 'Satisfiable', none):-
    !.

% The actual saturation procedure.
atp_loop([First|RestRaw], LoopsSoFar, FinalLoops, SZSResult, Refutation):-
    select_given(LoopsSoFar, [First|RestRaw], ChosenClause, RestOfToBeUsed),
    add_to_can_be_used(ChosenClause),
    findall(NewClause, do_resolution(ChosenClause, NewClause), ResolutionClauses),
    findall(NewClause, do_factoring(ChosenClause, NewClause), FactoringClauses),
    findall(NewClause, do_superposition(ChosenClause, NewClause), SuperpositionClauses),
    findall(NewClause, do_equality_resolution(ChosenClause, NewClause), EqualityResolutionClauses),
    findall(NewClause, do_equality_factoring(ChosenClause, NewClause), EqualityFactoringClauses),
    ur_resolution_clauses(ChosenClause, URClauses),
    append([ResolutionClauses, FactoringClauses, SuperpositionClauses,
            EqualityResolutionClauses, EqualityFactoringClauses, URClauses], InferredClauses),
    prepare_clauses(InferredClauses, PreparedClauses),
    delete_tautologies(PreparedClauses, DeTautologisedClauses),
    introspective_subsumption(DeTautologisedClauses, IntrospectivelyUnsubsumedClauses),
    database_forward_subsumption(IntrospectivelyUnsubsumedClauses, ForwardUnsubsumedClauses),
    discard_siblings_if_chosen_subsumed(ChosenClause, ForwardUnsubsumedClauses, NewClauses),
    database_backward_subsumption(NewClauses),
    append(RestOfToBeUsed, NewClauses, CandidateToBeUsed),
    findall(clause(Id, Literals, Parents, Role, InferenceRule, Weight),
            alive_clause(Id, Literals, Parents, Role, InferenceRule, Weight),
            DatabaseClauses),
    prune_pure_literals(DatabaseClauses, CandidateToBeUsed, NewToBeUsed),
    OneMoreLoop is LoopsSoFar + 1,
    atp_loop(NewToBeUsed, OneMoreLoop, FinalLoops, SZSResult, Refutation).

% Move the chosen clause into the database.
add_to_can_be_used(Clause):-
    assert_clause(Clause).

% If an inferred clause subsumed the chosen clause, discard the other
% inferred clauses (keeping any empty clause among them).
discard_siblings_if_chosen_subsumed(ChosenClause, NewClauses, Survivors):-
    member(SubsumingClause, NewClauses),
    clause_subsumed(ChosenClause, SubsumingClause),
    !,
    ( SubsumingClause = clause(_, [], _, _, _, _)
    -> Survivors = [SubsumingClause]
    ;  memberchk(clause(EmptyId, [], EP, ER, EI, EW), NewClauses)
    -> Survivors = [SubsumingClause, clause(EmptyId, [], EP, ER, EI, EW)]
    ;  Survivors = [SubsumingClause]
    ).

discard_siblings_if_chosen_subsumed(_, NewClauses, NewClauses).
