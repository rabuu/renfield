:- module(ur, [ur_resolution_clauses/2]).
:- use_module(database, [alive_clause/6, next_id/1]).
:- use_module(terms, [opposite_sign_literal/2, literal_is_equality/1]).
%=======================================
% UR RESOLUTION (as additive inference)
%=======================================

% Pick a non-unit nucleus: the chosen clause itself (a), or, when the chosen
% clause is a unit, any alive non-unit clause (b).
ur_nucleus(clause(ChosenId, ChosenLiterals, _, _, _, _), ChosenId, ChosenLiterals, a):-
    ChosenLiterals = [_, _|_].

ur_nucleus(clause(_, [_], _, _, _, _), NucleusId, NucleusLiterals, b):-
    alive_clause(NucleusId, NucleusLiterals, _, _, _, _),
    NucleusLiterals = [_, _|_].

% A: electrons for every resolved-away literal come from the database, unguarded.
do_ur_resolution(NucleusId, NucleusLiterals, a, _ChosenClause,
                 clause(Id, SurvivorList, [NucleusId|ElectronIds], plain, ur_resolution, weight)):-
    ur_survivor(NucleusLiterals, SurvivorList, ToResolve),
    ur_electrons(ToResolve, ElectronIds),
    next_id(Id).

% B: the chosen unit clause resolves away one nucleus literal, with the
% rest filled in from the database.
do_ur_resolution(NucleusId, NucleusLiterals, b,
                 clause(ChosenId, [ChosenLiteral], _, _, _, _),
                 clause(Id, SurvivorList, [NucleusId|ElectronIds], plain, ur_resolution, weight)):-
    ur_survivor(NucleusLiterals, SurvivorList, ToResolve),
    append(Before, [Target|After], ToResolve),
    \+ literal_is_equality(Target),
    opposite_sign_literal(Target, ChosenLiteral),
    ur_electrons_except(Before, ChosenId, BeforeIds),
    ur_electrons(After, AfterIds),
    append(BeforeIds, [ChosenId|AfterIds], ElectronIds),
    next_id(Id).

% Split Literals into zero or one kept survivor and the rest to resolve away.
ur_survivor(Literals, [], Literals).
ur_survivor(Literals, [Survivor], Rest):-
    select(Survivor, Literals, Rest).

% Find a unit electron clause for each literal to resolve away.
ur_electrons([], []).
ur_electrons([Literal|RestOfLiterals], [ElectronId|RestOfElectronIds]):-
    \+ literal_is_equality(Literal),
    opposite_sign_literal(Literal, NegatedLiteral),
    alive_clause(ElectronId, [NegatedLiteral], _, _, _, _),
    ur_electrons(RestOfLiterals, RestOfElectronIds).

% ur_electrons/2, but never reusing ForbiddenId as an electron.
ur_electrons_except([], _, []).
ur_electrons_except([Literal|RestOfLiterals], ForbiddenId, [ElectronId|RestOfElectronIds]):-
    \+ literal_is_equality(Literal),
    opposite_sign_literal(Literal, NegatedLiteral),
    alive_clause(ElectronId, [NegatedLiteral], _, _, _, _),
    ElectronId \== ForbiddenId,
    ur_electrons_except(RestOfLiterals, ForbiddenId, RestOfElectronIds).

%---- Cost bound: cap resolvent COUNT, never search effort ----%

ur_resolvent_limit(25).
ur_nucleus_limit(4).

% Generate UR-resolution clauses from ChosenClause, capped at
% ur_resolvent_limit/1 non-empty resolvents.
ur_resolution_clauses(ChosenClause, URClauses):-
    ur_nucleus_limit(NucleusLimit),
    findall(Clause,
            ( ur_nucleus(ChosenClause, NucleusId, NucleusLiterals, Role),
              once(findnsols(NucleusLimit, Clause,
                             do_ur_resolution(NucleusId, NucleusLiterals, Role, ChosenClause, Clause),
                             NucleusClauses0)),
              member(Clause, NucleusClauses0)
            ),
            AllClauses),
    partition(ur_is_refutation_, AllClauses, RefutationClauses, NonEmptyClauses),
    ur_resolvent_limit(Limit),
    length(RefutationClauses, RefutationCount),
    RemainingBudget is max(0, Limit - RefutationCount),
    ( length(NonEmptyClauses, Len), Len =< RemainingBudget
    -> CappedNonEmpty = NonEmptyClauses
    ;  length(CappedNonEmpty, RemainingBudget), append(CappedNonEmpty, _, NonEmptyClauses)
    ),
    append(RefutationClauses, CappedNonEmpty, URClauses).

% True if Clause is the empty clause.
ur_is_refutation_(clause(_, [], _, _, _, _)).
