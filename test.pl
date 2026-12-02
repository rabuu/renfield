:- consult('src/main.pl').

default_timeout(60).

problem(sat, 'KRS005-1').
problem(sat, 'NLP043-1').
problem(sat, 'SET777-1').
problem(sat, 'SWV010-1').
problem(sat, 'SYN059-1').

problem(easy, 'PUZ001-1').
problem(easy, 'PUZ011-1').
problem(easy, 'SYN003-1.006').
problem(easy, 'SYN009-3').
problem(easy, 'SYN068-1').

problem(mod, 'COL110-2').
problem(mod, 'GRP001-5').
problem(mod, 'KRS002-1').
problem(mod, 'PUZ031-1').
problem(mod, 'SYN328-1').

problem(hard, 'ALG002-1').
problem(hard, 'FLD001-3').
problem(hard, 'LCL064-1').
problem(hard, 'SWV292-2').
problem(hard, 'SYN556-1').

problem(eq, 'COM004-1').
problem(eq, 'LCL171-3').
problem(eq, 'PUZ020-1').
problem(eq, 'SET845-2').
problem(eq, 'SWV307-2').

problem(eqax, 'COM004-1+Eq').
problem(eqax, 'LCL171-3+Eq').
problem(eqax, 'PUZ020-1+Eq').
problem(eqax, 'SET845-2+Eq').
problem(eqax, 'SWV307-2+Eq').

categories([sat, easy, mod, hard, eqax, eq]).

% run/0, run/1: run every category, with the default or a given timeout.
run:-
    default_timeout(Timeout),
    run(Timeout).

run(Timeout):-
    categories(Categories),
    run_categories(Categories, Timeout).

% run_categories/2: run a chosen list of categories with a given timeout.
run_categories(Categories, Timeout):-
    forall(member(Category, Categories), run_category(Category, Timeout)).

% run_category/2: run every problem in one category with a given timeout.
run_category(Category, Timeout):-
    format("~n% === Category: ~w (timeout ~ws) ===~n", [Category, Timeout]),
    forall(problem(Category, Name), run_problem(Name, Timeout)).

run_problem(Name):-
    default_timeout(Timeout),
    run_problem(Name, Timeout).

run_problem(Name, Timeout):-
    atomic_list_concat(['problems/', Name, '.p'], Path),
    prove(Path, Timeout).
