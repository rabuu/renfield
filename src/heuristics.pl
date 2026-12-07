:- module(heuristics, [select_given/4]).
%=======================================
% HEURISTICS for given-clause selection
%=======================================

% age/weight ratio
selection_ratio(5).

% Pick the next given clause: input clauses first, then alternating
% age (oldest first) and weight (lightest first) order.
select_given(Tick, ToBeUsed, Chosen, Rest):-
    (  ToBeUsed = [clause(_, _, [], _, _, _)|_]
    -> ToBeUsed = [Chosen|Rest]
    ;  selection_ratio(Ratio),
       0 is Tick mod Ratio
    -> ToBeUsed = [Chosen|Rest]
    ;  lightest_id(ToBeUsed, Id),
       take_clause(Id, ToBeUsed, Chosen, Rest)
    ).

% Id of the clause with the lowest weight.
lightest_id([clause(Id, _, _, _, _, Weight)|RestOfClauses], LightestId):-
    lightest_id(RestOfClauses, Id, Weight, LightestId).

lightest_id([], Id, _, Id).

lightest_id([clause(Id, _, _, _, _, Weight)|RestOfClauses], BestId, BestWeight, LightestId):-
    ( Weight < BestWeight
    -> lightest_id(RestOfClauses, Id, Weight, LightestId)
    ;  lightest_id(RestOfClauses, BestId, BestWeight, LightestId)
    ).

% Remove the clause with the given Id from the list, order preserved.
take_clause(Id, [clause(CId, Literals, Parents, Role, InferenceRule, Weight)|RestOfClauses],
            Chosen, Rest):-
    (  CId == Id
    -> Chosen = clause(CId, Literals, Parents, Role, InferenceRule, Weight),
       Rest = RestOfClauses
    ;  Rest = [clause(CId, Literals, Parents, Role, InferenceRule, Weight)|RestWithoutChosen],
       take_clause(Id, RestOfClauses, Chosen, RestWithoutChosen)
    ).
