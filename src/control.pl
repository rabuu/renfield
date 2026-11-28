%==================================================================================================
%----Overall control of ANL loop
%==================================================================================================
%--------------------------------------------------------------------------------------------------
%----Entry point to prover. Read clauses and call ANL loop
prove(FileName, TimeLimit):-
    write('%--------------------------------------------------------'), nl,
    write('% ANLLoop running on '),
    write(FileName), nl,
    initialise_deduction(FileName, ToBeUsed),
    StartTime is cputime,
    call_with_time_limit(
        TimeLimit,
        catch(atp_loop(ToBeUsed, 0, Loops, SZSResult, Refutation), SWIError,
              (swi_error_to_SZS(SWIError, SZSError), SZSResult = SZSError, Refutation = none, Loops = unknown))
    ),
    EndTime is cputime,
    CPUTime is EndTime - StartTime,
    write('% SZS status '),
    write(SZSResult),
    write(' for '),
    write(FileName),
    write(' : CPU = '),
    write(CPUTime),
    write('; Loops = '),
    write(Loops), nl,
    ( SZSResult == 'Unsatisfiable'
    -> ( write('% SZS output start Refutation for '),
         write(FileName), nl,
         write(Refutation), nl,
         write('% SZS output end Refutation for '),
         write(FileName), nl
       ) ;
      true
    ),
    write('%--------------------------------------------------------'), nl,
    !.
%--------------------------------------------------------------------------------------------------
swi_error_to_SZS(time_limit_exceeded, 'Timeout').

swi_error_to_SZS(error(resource_error(_), _), 'ResourceOut').
%--------------------------------------------------------------------------------------------------
initialise_deduction(FileName, ProblemClauses):-
    retractall(cnf(_, _, _)),
    read_cnfs_from_file(FileName, ProblemClauses).
%--------------------------------------------------------------------------------------------------
%----Test if a proof has been found
atp_loop(ToBeUsed, Loops, Loops, 'Unsatisfiable', none):-
    member(cnf(_, [], _), ToBeUsed),
    !.

%----Test if no proof can be found
atp_loop([], Loops, Loops, 'Satisfiable', none):-
    !.

%----Take first to_be_used clause and do inferences
atp_loop([ChosenClause|RestOfToBeUsed], LoopsSoFar, FinalLoops, SZSResult, Refutation):-
    %DEBUG write('----ToBeUsed is'),write([ChosenClause|RestOfToBeUsed]),nl,
%----Move the to_be_used clause to can_be_used
    add_to_can_be_used(ChosenClause),
    %----Do all possible inferences
    findall(NewClause, do_inference(ChosenClause, NewClause), NewClauses),
    %DEBUG write('----The new clauses are'),write(NewClauses),nl,
%----Create new to_be_used list and loop. Breadth first search
    append(RestOfToBeUsed, NewClauses, NewToBeUsed),
    %----Go round the loop. Note this should be tail recursion optimized. If it's not then buy a
%----better Prolog or place a cut here.
    OneMoreLoop is LoopsSoFar + 1,
    atp_loop(NewToBeUsed, OneMoreLoop, FinalLoops, SZSResult, Refutation).
%--------------------------------------------------------------------------------------------------
%----Store can_be_used clause in the database
add_to_can_be_used(Clause):-
    assertz(Clause).
