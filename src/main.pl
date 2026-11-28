% Dev entry point: `swipl src/main.pl` consults all modules below via include/1.
% This file is also the single source of truth for module order — build.sh
% parses these directives to reconstruct a flat, submittable .pl file.
:- include('operators.pl').
:- include('control.pl').
:- include('inference.pl').
:- include('subsumption.pl').
:- include('reader.pl').
