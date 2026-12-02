:- module(clauses, [clause/6, next_id/1, reset_ids/0, opposite_sign_literal/2]).
%=======================================
% CLAUSE record and id allocation
%=======================================

% clause(Id, Literals, Parents, Rule, Weight, Alive).
%   Id       - unique integer, assigned once, never reused.
%   Literals - list of literals (~Atom negative, Atom positive).
%   Parents  - [] for input clauses, [ParentId, ...] for derived ones.
%   Rule     - input clauses: original TPTP status (axiom/negated_conjecture/...).
%              derived clauses: name of the inference rule that produced them.
%   Weight   - placeholder until Phase 2 defines a real weight function.
%   Alive    - alive/dead; dead clauses are kept, never retracted, so Parents
%              links stay resolvable for proof reconstruction.
:- dynamic clause/6.

:- nb_setval(clause_counter, 0).

% Hand out a fresh, never-reused clause id.
next_id(Id):-
    nb_getval(clause_counter, Id),
    NextId is Id + 1,
    nb_setval(clause_counter, NextId).

% Restart id allocation from 0, for a fresh problem run.
reset_ids:-
    nb_setval(clause_counter, 0).

% The literal of opposite sign for the same atom: ~Atom <-> Atom.
opposite_sign_literal(~ Atom, Atom):-
    !.

opposite_sign_literal(Atom, ~ Atom).
