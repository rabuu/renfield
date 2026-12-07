:- module(database, [clause/6, alive_clause/6, assert_clause/1, kill/1, retract_all_clauses/0, next_id/1, reset_ids/0, input_name/2, assert_input_name/2, equality_present/0, assert_equality_present/0, reset_equality_present/0, survivor_id/1, clear_survivor_ids/0, assert_survivor_ids/1, clause_signature/4, assert_clause_signature/4, clean_orphaned_signatures/0]).
%=======================================
% DATABASE definitions and helpers
%=======================================

% Wipe the database for a fresh problem run.
retract_all_clauses:-
    retractall(clause(_, _, _, _, _, _)),
    retractall(alive(_)),
    retractall(input_name(_, _)),
    retractall(survivor_id(_)),
    retractall(clause_signature(_, _, _, _)).

%---- CLAUSE ----%

% clause(Id, Literals, Parents, Role, InferenceRule, Weight).
%   Id            - unique integer, assigned once, never reused.
%   Literals      - list of literals (~Atom negative, Atom positive).
%   Parents       - [] for input clauses, [ParentId, ...] for derived ones.
%   Role          - TPTP role
%   InferenceRule - name of producing inference; `none` for input clauses.
%   Weight        - clause_weight(Literals), MUST be established by prepare_clauses/2.
%
% This store is append-only
:- dynamic clause/6.

% Flag on clause whether it is alive in CanBeUsed.
:- dynamic alive/1.

% clause/6, restricted to currently alive clauses.
alive_clause(Id, Literals, Parents, Role, InferenceRule, Weight):-
    clause(Id, Literals, Parents, Role, InferenceRule, Weight),
    alive(Id).

% Add a new clause to the database: the immutable fact, plus its alive/1 flag.
assert_clause(clause(Id, Literals, Parents, Role, InferenceRule, Weight)):-
    assertz(clause(Id, Literals, Parents, Role, InferenceRule, Weight)),
    assertz(alive(Id)).

% Kill a clause: retract only its alive/1 flag.
kill(Id):-
    retractall(alive(Id)).

% Clause ID counter.
:- nb_setval(clause_counter, 0).

% Hand out a fresh, never-reused clause id.
next_id(Id):-
    nb_getval(clause_counter, Id),
    NextId is Id + 1,
    nb_setval(clause_counter, NextId).

% Restart id allocation from 0, for a fresh problem run.
reset_ids:-
    nb_setval(clause_counter, 0).

%---- INPUT NAME ----%

% input_name(Id, Name).
% The original TPTP name of an input clause for pretty proof output.
:- dynamic input_name/2.

% Skip a Name that would collide with a derived clause's display.
assert_input_name(_, Name):-
    ( integer(Name) ; input_name(_, Name) ),
    !.

assert_input_name(Id, Name):-
    assertz(input_name(Id, Name)).

%---- EQUALITY PRESENT ----%

% A flag whether there are equality predicates.
:- nb_setval(equality_present, false).

assert_equality_present:-
    nb_setval(equality_present, true).

equality_present:-
    nb_getval(equality_present, true).

% Restart equality tracking, for a fresh problem run.
reset_equality_present:-
    nb_setval(equality_present, false).

%---- SURVIVOR IDS ----%

% survivor_id(Id).
% Scratch set used by the pure-literal-deletion fixed point
:- dynamic survivor_id/1.

clear_survivor_ids:-
    retractall(survivor_id(_)).

% Assert each Id in the list as a survivor_id/1 fact.
assert_survivor_ids([]).
assert_survivor_ids([Id|RestOfIds]):-
    assertz(survivor_id(Id)),
    assert_survivor_ids(RestOfIds).

%---- CLAUSE SIGNATURE ----%

% clause_signature(Id, Keys, LiteralCount, Weight).
:- dynamic clause_signature/4.

assert_clause_signature(Id, Keys, LiteralCount, Weight):-
    assertz(clause_signature(Id, Keys, LiteralCount, Weight)).

% Drop clause_signature entries for ids NOT currently marked via survivor_id/1.
clean_orphaned_signatures:-
    forall(
        ( clause_signature(Id, _, _, _), \+ survivor_id(Id) ),
        retractall(clause_signature(Id, _, _, _))
    ).
