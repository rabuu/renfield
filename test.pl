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

problem(moderate, 'COL110-2').
problem(moderate, 'GRP001-5').
problem(moderate, 'KRS002-1').
problem(moderate, 'PUZ031-1').
problem(moderate, 'SYN328-1').

problem(hard, 'ALG002-1').
problem(hard, 'FLD001-3').
problem(hard, 'LCL064-1').
problem(hard, 'SWV292-2').
problem(hard, 'SYN556-1').

problem(equality_ax, 'COM004-1+Eq').
problem(equality_ax, 'LCL171-3+Eq').
problem(equality_ax, 'PUZ020-1+Eq').
problem(equality_ax, 'SET845-2+Eq').
problem(equality_ax, 'SWV307-2+Eq').

problem(equality, 'COM004-1').
problem(equality, 'LCL171-3').
problem(equality, 'PUZ020-1').
problem(equality, 'SET845-2').
problem(equality, 'SWV307-2').

categories([sat, easy, moderate, hard, equality_ax, equality]).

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
