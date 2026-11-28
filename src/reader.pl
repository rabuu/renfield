%==================================================================================================
%----This module holds the clauses for reading input sets in TPTP format.
%==================================================================================================
%--------------------------------------------------------------------------------------------------
%----Read input clauses from a file, doing includes too
read_cnfs_from_file(FileName, InputClauses):-
    tptp_path_name(FileName, PathName),
    (PathName \== user -> (
                              current_input(CurrentInput),
                              open(PathName, read, InputStream),
                              set_input(InputStream))
    ;   true),
    %----Read in the clauses, doing includes
    read_cnfs(InputClauses),
    %----Cut, so that later errors do not try to read more input clauses
    !,
    %----Restore output direction
    (PathName \== user -> (
                              close(InputStream),
                              set_input(CurrentInput))
    ;   true).
%--------------------------------------------------------------------------------------------------
%----Read in clauses from current input device, until eof
read_cnfs(InputClauses):-
    read(PrologTerm),
    \+ (PrologTerm == end_of_file),
    !,
    %----Check if an include, and return all clauses resulting
    filter_for_clauses(PrologTerm, InputClauseList),
    read_cnfs(RestOfClauses),
    append(InputClauseList, RestOfClauses, InputClauses).

read_cnfs([]).
%--------------------------------------------------------------------------------------------------
%----Determine what to do with the term read.
filter_for_clauses(cnf(Name, _Status, Literals), [cnf(Name, ListOfLiterals, weight)]):-
    !,
    convert_clause_to_list(Literals, ListOfRawLiterals),
    convert_equality(ListOfRawLiterals, ListOfLiterals).

%----Include directive cause recursive call to the top level to read the included file.
filter_for_clauses(include(FileName), InputClauses):-
    !,
    read_cnfs_from_file(FileName, InputClauses).
%--------------------------------------------------------------------------------------------------
convert_clause_to_list((LHS | RHS), Literals):-
    !,
    convert_clause_to_list(LHS, LHSLiterals),
    convert_clause_to_list(RHS, RHSLiterals),
    append(LHSLiterals, RHSLiterals, Literals).

convert_clause_to_list(Literal, [Literal]).
%--------------------------------------------------------------------------------------------------
%----Convert equality
convert_equality([], []).

convert_equality([FirstLiteral|RestOfLiterals], [FirstConvertedLiteral|RestOfConvertedLiterals]):-
    !,
    convert_equality(FirstLiteral, FirstConvertedLiteral),
    convert_equality(RestOfLiterals, RestOfConvertedLiterals).

%----Special hack for !=, with ! as a postfix operator
convert_equality(LHS = RHS, ~ (RealLHS = RHS)):-
    nonvar(LHS),
    LHS = !(RealLHS),
    !.

convert_equality(~ Atom, ~ ConvertedAtom):-
    !,
    convert_equality(Atom, ConvertedAtom).

convert_equality(Atom, Atom).
%--------------------------------------------------------------------------------------------------
%----Make a completed path name from the TPTP directory and the file name. If the pathname is user,
%----then do nothing.
tptp_path_name(user, user):-
    !.

%----If the file exists locally, then add nothing
tptp_path_name(FileName, FileName):-
    %Eclipse    exists(FileName),
    exists_file(FileName),
    !.

%----If leading Axioms, then prepend TPTP
tptp_path_name(AxiomIncludeName, PathName):-
    atom_chars(AxiomIncludeName, ['A', 'x', 'i', 'o', 'm', 's', '/'|_]),
    !,
    tptp_directory(Directory),
    atomic_list_concat([Directory, '/', AxiomIncludeName], PathName).

%----If no leading /, then put the TPTP directory + Problems + domain on front
tptp_path_name(FileName, PathName):-
    atom_chars(FileName, [C1, C2, C3|RestFileNameChars]),
    atom_chars(Domain, [C1, C2, C3]),
    (   append(_, ['.', 'p'], RestFileNameChars)
    ->  FullFileName = FileName
    ;   atom_concat(FileName, '.p', FullFileName)   ),
    tptp_directory(Directory),
    atomic_list_concat([Directory, '/Problems/', Domain, '/', FullFileName], PathName).
