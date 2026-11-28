:- use_module(library(time)).
:- set_prolog_flag(occurs_check, true).

% Postfix `!` for TPTP's `!=`.
:- op(100, xf, '!').
:- op(405, xfx, '=').
:- op(410, fy, ~).
:- (system_mode(true), op(502, xfy, '|'), system_mode(false)).

% Directory containing TPTP's Problems and Axioms.
tptp_directory('/home/tptp/TPTP').

% cnf/3 stores a clause's name, list of literals, and weight.
:- dynamic cnf/3.
