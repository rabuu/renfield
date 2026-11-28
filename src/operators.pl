%==================================================================================================
%----Operator definitions and global flags/declarations shared by the rest of the prover.
%==================================================================================================
%Eclipse :-use_module(library(iso)).
%Eclipse :-use_module(library(numbervars)).
%Eclipse :-set_flag(occur_check,on).
:-use_module(library(time)). %%swi
:-set_prolog_flag(occurs_check, true). %%swi
%--------------------------------------------------------------------------------------------------
%-----Operator definitions for clauses
%----Postfix for !=
:-op(100, xf, '!').
:-op(405, xfx, '=').
:-op(410, fy, ~).
% :-op(502,xfy,'|').
%FOR SWI
:-(system_mode(true), op(502, xfy, '|'), system_mode(false)).
%--------------------------------------------------------------------------------------------------
%----If you want to process problems from the TPTP, set this to the directory containing Problems
%----and Axioms.
tptp_directory('/home/tptp/TPTP').
%--------------------------------------------------------------------------------------------------
%----cnf/3 stores the name, list of literals, and weight of a clause
:-dynamic cnf/3.
