:- module(prelude, [op(100, xf, '!'), op(405, xfx, '='), op(410, fy, ~), tptp_directory/1, cnf/3]).
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%                                            %
% RENFIELD                                   %
%                                            %
% An automatic theorem prover for the course %
% "Automated Deduction" at TU Wien in 2026W. %
%                                            %
% by Rasmus Buurman                          %
%                                            %
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

:- use_module(library(time)).
:- set_prolog_flag(occurs_check, true).

:- op(100, xf, '!').
:- op(405, xfx, '=').
:- op(410, fy, ~).
:- (system_mode(true), op(502, xfy, '|'), system_mode(false)).

tptp_directory('/home/tptp/TPTP').

:- dynamic cnf/3.
