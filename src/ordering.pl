:- module(ordering, [literal_greater/2, literal_maximal/2, clause_weight/2, term_greater/2]).
:- use_module(terms, [literal_sign_atom/3]).
%=======================================
% ORDERING of terms/literals/clauses
%=======================================

%---- KBO ----%

% KBO weight: 1 for a variable, 2 plus the sum of argument weights otherwise.
term_weight(Term, 1):-
    var(Term),
    !.

term_weight(Term, 2):-
    atomic(Term),
    !.

term_weight(Term, Weight):-
    compound(Term),
    Term =.. [_|Args],
    maplist(term_weight, Args, ArgWeights),
    sum_list(ArgWeights, ArgsWeight),
    Weight is ArgsWeight + 2.

% All variable occurrences in Term, including duplicates, left to right.
occurring_variables(Term, [Term]):-
    var(Term),
    !.

occurring_variables(Term, []):-
    atomic(Term),
    !.

occurring_variables(Term, Variables):-
    compound(Term),
    Term =.. [_|Args],
    maplist(occurring_variables, Args, VariableLists),
    append(VariableLists, Variables).

% How many occurrences of Variable (by identity, not just unifiability) appear in Term.
count_occurrences(Variable, Term, Count):-
    occurring_variables(Term, Variables),
    include(==(Variable), Variables, Matches),
    length(Matches, Count).

% KBO's variable condition: every variable of T occurs in S at least as often as in T.
variable_condition(S, T):-
    occurring_variables(T, TVariables),
    forall(member(Variable, TVariables),
           ( count_occurrences(Variable, S, CountInS),
             count_occurrences(Variable, T, CountInT),
             CountInS >= CountInT
           )).

% Precedence over symbols: higher arity wins; tie-break alphabetically on the name.
symbol_greater(Term1, Term2):-
    functor(Term1, Name1, Arity1),
    functor(Term2, Name2, Arity2),
    ( Arity1 > Arity2
    -> true
    ;  Arity1 == Arity2,
      Name1 @> Name2
    ).

% KBO comparison: true if Term1 is strictly greater than Term2.
term_greater(Term1, Term2):-
    \+ var(Term1),
    term_weight(Term1, Weight1),
    term_weight(Term2, Weight2),
    variable_condition(Term1, Term2),
    ( Weight1 > Weight2
    -> true
    ;  Weight1 == Weight2,
      \+ var(Term2),
      compare_same_weight(Term1, Term2)
    ).

% Break a weight tie by argument comparison, or else symbol precedence.
compare_same_weight(Term1, Term2):-
    functor(Term1, Name, Arity),
    functor(Term2, Name, Arity),
    !,
    Term1 =.. [Name|Args1],
    Term2 =.. [Name|Args2],
    lexicographically_greater(Args1, Args2).
compare_same_weight(Term1, Term2):-
    symbol_greater(Term1, Term2).

% Left-to-right lexicographic comparison of two argument lists.
lexicographically_greater([Arg1|RestArgs1], [Arg2|RestArgs2]):-
    ( Arg1 == Arg2
    -> lexicographically_greater(RestArgs1, RestArgs2)
    ;  term_greater(Arg1, Arg2)
    ).

%---- BAG ORDERING ----%

% Encode a literal as a multiset of multisets, for comparison by multiset
% extension of term_greater/2.
%
%   positive L         -> [[L]]
%   negative ~L        -> [[L,L]]
%   positive S = T     -> [[S],[T]]
%   negative ~(S = T)  -> [[S,T]]
literal_bag(Literal, Bag):-
    literal_sign_atom(Literal, Sign, Atom),
    atom_bag(Sign, Atom, Bag).

atom_bag(pos, (S = T), [[S], [T]]):-
    !.
atom_bag(neg, (S = T), [[S, T]]):-
    !.
atom_bag(pos, Atom, [[Atom]]).
atom_bag(neg, Atom, [[Atom, Atom]]).

% Remove one occurrence of an element identical (==) to X from a list.
select_identical(X, [Y|RestOfList], RestOfList):-
    X == Y,
    !.
select_identical(X, [Y|RestOfList], [Y|RestWithoutX]):-
    select_identical(X, RestOfList, RestWithoutX).

% Discard pairs of identical elements, one from each bag, until none remain in common.
discard_common(Bag1, Bag2, Rest1, Rest2):-
    member(Element, Bag1),
    select_identical(Element, Bag1, Bag1WithoutElement),
    select_identical(Element, Bag2, Bag2WithoutElement),
    !,
    discard_common(Bag1WithoutElement, Bag2WithoutElement, Rest1, Rest2).
discard_common(Bag1, Bag2, Bag1, Bag2).

% Multiset extension of term_greater/2.
term_bag_greater(Bag1, Bag2):-
    discard_common(Bag1, Bag2, Rest1, Rest2),
    Rest1 \== [],
    forall(member(Element2, Rest2), ( member(Element1, Rest1), term_greater(Element1, Element2) )).

% term_bag_greater/2 lifted to literal bags.
literal_bag_greater(Bag1, Bag2):-
    discard_common(Bag1, Bag2, Rest1, Rest2),
    Rest1 \== [],
    forall(member(Element2, Rest2), ( member(Element1, Rest1), term_bag_greater(Element1, Element2) )).

% True if Literal1 is strictly greater than Literal2.
literal_greater(Literal1, Literal2):-
    literal_bag(Literal1, Bag1),
    literal_bag(Literal2, Bag2),
    literal_bag_greater(Bag1, Bag2).

% True if no other literal in Literals is literal_greater than Literal
literal_maximal(Literal, Literals):-
    \+ ( member(Other, Literals),
         literal_greater(Other, Literal)
       ).

% Weight of a clause: the sum of its literals' underlying atoms' weights.
clause_weight(Literals, Weight):-
    clause_weight(Literals, 0, Weight).

clause_weight([], Weight, Weight).

clause_weight([Literal|RestOfLiterals], WeightSoFar, Weight):-
    literal_sign_atom(Literal, _, Atom),
    term_weight(Atom, AtomWeight),
    NewWeightSoFar is WeightSoFar + AtomWeight,
    clause_weight(RestOfLiterals, NewWeightSoFar, Weight).
