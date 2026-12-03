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

problem(mid, 'COL110-2').
problem(mid, 'GRP001-5').
problem(mid, 'KRS002-1').
problem(mid, 'PUZ031-1').
problem(mid, 'SYN328-1').

problem(hard, 'ALG002-1').
problem(hard, 'FLD001-3').
problem(hard, 'LCL064-1').
problem(hard, 'SWV292-2').
problem(hard, 'SYN556-1').

problem(eq_ax, 'COM004-1+Eq').
problem(eq_ax, 'LCL171-3+Eq').
problem(eq_ax, 'PUZ020-1+Eq').
problem(eq_ax, 'SET845-2+Eq').
problem(eq_ax, 'SWV307-2+Eq').

problem(eq, 'COM004-1').
problem(eq, 'LCL171-3').
problem(eq, 'PUZ020-1').
problem(eq, 'SET845-2').
problem(eq, 'SWV307-2').

categories([sat, easy, mid, hard, eq_ax, eq]).

run:-
    default_timeout(Timeout),
    run(Timeout).

run(Timeout):-
    categories(Categories),
    run_categories(Categories, Timeout).

run_categories(Categories):-
    default_timeout(Timeout),
    run_categories(Categories, Timeout).

run_categories(Categories, Timeout):-
    forall(member(Category, Categories), run_category(Category, Timeout)).

run_category(Category):-
    default_timeout(Timeout),
    run_category(Category, Timeout).

run_category(Category, Timeout):-
    format("~n% === Category: ~w (timeout ~ws) ===~n", [Category, Timeout]),
    forall(problem(Category, Name), run_problem(Name, Timeout)).

run_problem(Name):-
    default_timeout(Timeout),
    run_problem(Name, Timeout).

run_problem(Name, Timeout):-
    atomic_list_concat(['problems/', Name, '.p'], Path),
    prove(Path, Timeout).
