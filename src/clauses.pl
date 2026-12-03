:- module(clauses, [clause/6, alive_clause/6, assert_clause/1, kill/1, retract_all_clauses/0, next_id/1, reset_ids/0, opposite_sign_literal/2, literal_sign_atom/3, literal_is_equality/1, input_name/2, assert_input_name/2, equality_present/0, assert_equality_present/0, reset_equality_present/0]).
:- use_module(prelude, [op(410, fy, ~)]).
%=======================================
% CLAUSES and their properties
%=======================================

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

% Wipe the database for a fresh problem run.
retract_all_clauses:-
    retractall(clause(_, _, _, _, _, _)),
    retractall(alive(_)),
    retractall(input_name(_, _)).

:- nb_setval(clause_counter, 0).

% Hand out a fresh, never-reused clause id.
next_id(Id):-
    nb_getval(clause_counter, Id),
    NextId is Id + 1,
    nb_setval(clause_counter, NextId).

% Restart id allocation from 0, for a fresh problem run.
reset_ids:-
    nb_setval(clause_counter, 0).

%---- TERM HELPERS %----

opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).

% Decompose a literal into its sign (pos/neg) and underlying atom.
literal_sign_atom(~ Atom, neg, Atom):-
    !.

literal_sign_atom(Atom, pos, Atom).

literal_is_equality(~ Atom):-
    !,
    functor(Atom, '=', 2).

literal_is_equality(Atom):-
    functor(Atom, '=', 2).

%---- INPUT NAME ----%

% input_name(Id, Name).
% The original TPTP name of an input clause for pretty proof output.
:- dynamic input_name/2.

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
