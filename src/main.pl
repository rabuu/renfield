%==================================================================================================
%----Entry point for development. Loads all modules in dependency order via include/1, so that
%----swipl can just consult this file directly (`swipl src/main.pl`).
%----
%----build.sh parses the include/1 directives below (in order) to reconstruct a single flat
%----submittable .pl file, so keep this as the sole, authoritative module list/order.
%==================================================================================================
:- include('operators.pl').
:- include('control.pl').
:- include('inference.pl').
:- include('subsumption.pl').
:- include('reader.pl').
