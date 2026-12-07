:- module(reader, [read_cnfs_from_file/2]).
:- use_module(prelude, [op(100, xf, '!'), op(405, xfx, '='), op(410, fy, ~), tptp_directory/1]).
:- use_module(database, [next_id/1, assert_input_name/2, assert_equality_present/0]).
:- use_module(terms, [literal_is_equality/1]).
%=======================================
% READER for TPTP input problem files
%=======================================

% Read TPTP clauses from FileName, following include/1 directives.
read_cnfs_from_file(FileName, InputClauses):-
    tptp_path_name(FileName, PathName),
    (  PathName == user
    -> read_cnfs(InputClauses),
       !   % commit, so later errors do not try to read more input clauses
    ;  current_input(CurrentInput),
       setup_call_cleanup(
           ( open(PathName, read, InputStream),
             set_input(InputStream) ),
           ( read_cnfs(InputClauses),
             ! ),
           ( set_input(CurrentInput),
             close(InputStream) ))
    ).

% Read clauses from the current input stream until end of file.
read_cnfs(InputClauses):-
    read(PrologTerm),
    \+ (PrologTerm == end_of_file),
    !,
    filter_for_clauses(PrologTerm, InputClauseList),
    read_cnfs(RestOfClauses),
    append(InputClauseList, RestOfClauses, InputClauses).
read_cnfs([]).

% Drop a cnf/4 or cnf/5 term's optional annotations and delegate to cnf/3.
filter_for_clauses(cnf(Name, Status, Literals, _Source), InputClauses):-
    !,
    filter_for_clauses(cnf(Name, Status, Literals), InputClauses).

filter_for_clauses(cnf(Name, Status, Literals, _Source, _UsefulInfo), InputClauses):-
    !,
    filter_for_clauses(cnf(Name, Status, Literals), InputClauses).

% Convert a cnf/3 term into a clause.
filter_for_clauses(cnf(Name, Status, Literals), InputClauses):-
    !,
    convert_clause_to_list(Literals, ListOfRawLiterals),
    convert_equality(ListOfRawLiterals, ListOfConvertedLiterals),
    ( member(TrueLiteral, ListOfConvertedLiterals), is_trivially_true_literal(TrueLiteral)
    -> InputClauses = []
    ;  exclude(is_trivially_false_literal, ListOfConvertedLiterals, ListOfLiterals),
      ( member(Literal, ListOfLiterals), literal_is_equality(Literal)
      -> assert_equality_present
      ;  true
      ),
      next_id(Id),
      assert_input_name(Id, Name),
      InputClauses = [clause(Id, ListOfLiterals, [], Status, none, weight)]
    ).

% A TPTP include/1 directive: recurse to read the included file's clauses.
filter_for_clauses(include(FileName), InputClauses):-
    !,
    read_cnfs_from_file(FileName, InputClauses).

% TPTP's $true/$false distinguished constants:
% a $true (or ~$false) disjunct makes the whole clause a tautology;
% a $false (or ~$true) disjunct contributes nothing and is simply dropped.
is_trivially_true_literal('$'(true)):-
    !.

is_trivially_true_literal(~ '$'(false)):-
    !.

is_trivially_false_literal('$'(false)):-
    !.

is_trivially_false_literal(~ '$'(true)):-
    !.

% Flatten a '|'-disjunction term into a list of literals.
convert_clause_to_list((LHS | RHS), Literals):-
    !,
    convert_clause_to_list(LHS, LHSLiterals),
    convert_clause_to_list(RHS, RHSLiterals),
    append(LHSLiterals, RHSLiterals, Literals).
convert_clause_to_list(Literal, [Literal]).

% convert_equality/2 mapped over a list.
convert_equality([], []).
convert_equality([FirstLiteral|RestOfLiterals], [FirstConvertedLiteral|RestOfConvertedLiterals]):-
    !,
    convert_equality(FirstLiteral, FirstConvertedLiteral),
    convert_equality(RestOfLiterals, RestOfConvertedLiterals).

% `LHS != RHS`, parsed via the postfix `!` operator as `!(LHS) = RHS`.
convert_equality(LHS = RHS, ~ (RealLHS = RHS)):-
    nonvar(LHS),
    LHS = !(RealLHS),
    !.

convert_equality(~ Atom, ~ ConvertedAtom):-
    !,
    convert_equality(Atom, ConvertedAtom).

convert_equality(Atom, Atom).

% Resolve FileName to an actual path to open.
tptp_path_name(user, user):-
    !.

% A file that exists locally is used as-is.
tptp_path_name(FileName, FileName):-
    exists_file(FileName),
    !.

% Leading "Axioms/": resolve relative to the TPTP directory as-is.
tptp_path_name(AxiomIncludeName, PathName):-
    atom_chars(AxiomIncludeName, ['A', 'x', 'i', 'o', 'm', 's', '/'|_]),
    !,
    tptp_directory(Directory),
    atomic_list_concat([Directory, '/', AxiomIncludeName], PathName).

% Otherwise: resolve under TPTP's Problems/<domain>/, inferring the domain
% from the file name's first 3 characters (e.g. "PUZ001-1" -> domain "PUZ").
tptp_path_name(FileName, PathName):-
    atom_chars(FileName, [C1, C2, C3|RestFileNameChars]),
    atom_chars(Domain, [C1, C2, C3]),
    (   append(_, ['.', 'p'], RestFileNameChars)
    ->  FullFileName = FileName
    ;   atom_concat(FileName, '.p', FullFileName)   ),
    tptp_directory(Directory),
    atomic_list_concat([Directory, '/Problems/', Domain, '/', FullFileName], PathName).
