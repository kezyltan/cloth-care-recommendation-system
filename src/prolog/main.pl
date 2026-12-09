/*  main.pl
    Cloth Care Recommendation System - CONSOLE INTERFACE

    Run:   swipl src/prolog/main.pl
    Every answer typed at a prompt is a Prolog term ending with a period, e.g.
        Fabrics  > [cotton-60, polyester-40].
        Colour   > dark.
*/

:- ensure_loaded(rules).
:- initialization(main, main).

main :-
    banner,
    menu_loop.

banner :-
    nl,
    writeln('=============================================='),
    writeln('      CLOTH CARE RECOMMENDATION SYSTEM'),
    writeln('      IT 405 Logic Programming - SWI-Prolog'),
    writeln('=============================================='),
    nl.

menu_loop :-
    writeln('  1. Get a care recommendation for a garment'),
    writeln('  2. Try a sample garment'),
    writeln('  3. Sort the sample garments into laundry loads'),
    writeln('  4. List known fabrics, stains and features'),
    writeln('  5. Washing machine or kusot? (all clothing types)'),
    writeln('  6. Compare one clothing type across all cloth qualities'),
    writeln('  7. Exit'),
    prompt_term('Choice', Choice),
    (   Choice == 7
    ->  writeln('Goodbye!')
    ;   handle(Choice) -> nl, menu_loop
    ;   writeln('  Please enter a number from 1 to 7, followed by a period.'), nl,
        menu_loop
    ).

% prompt_term(+Label, -Term): read one Prolog term; syntax errors are caught.
prompt_term(Label, Term) :-
    format('~w > ', [Label]), flush_output,
    catch(read_term(user_input, T, []), E,
          ( print_message(error, E), T = '$invalid' )),
    (   T == end_of_file -> halt ; Term = T ).

handle(1) :-
    nl, writeln('Describe the garment (end every answer with a period).'),
    findall(T, clothing(T, _, _, _), Ts),
    format('  Clothing types  : ~w~n', [Ts]),
    writeln('  Type other.  if the clothing is not in the list.'),
    prompt_term('Clothing', Type),
    findall(Q, quality(Q, _, _), Qs),
    format('  Cloth quality   : ~w~n', [Qs]),
    prompt_term('Quality ', Quality),
    writeln('  Fabrics example : [cotton-60, polyester-40].'),
    (   Type \== other -> writeln('  Type default.  to use the typical fabric of this clothing.') ; true ),
    prompt_term('Fabrics ', Fs),
    writeln('  Colour          : white | light | bright | dark'),
    prompt_term('Colour  ', C),
    writeln('  Soil level      : light | normal | heavy'),
    prompt_term('Soil    ', S),
    writeln('  Stains example  : [coffee, grass].  or  [].'),
    prompt_term('Stains  ', St),
    findall(X, feature(X, _), Xs), format('  Features (optional) from ~w, e.g. [knit]. or [].~n', [Xs]),
    prompt_term('Features', Ft),
    (   Type == other
    ->  (   Quality == good -> Ft1 = Ft
        ;   is_list(Ft) -> Ft1 = [Quality|Ft]
        ;   Ft1 = Ft ),
        show_plan(garment(Fs, C, S, St, Ft1))
    ;   clothing_plan(Type, Quality, Fs, C, S, St, Ft, P),
        format('~nProlog query: clothing_plan(~q, ~q, ~q, ~q, ~q, ~q, ~q, Plan).~n',
               [Type, Quality, Fs, C, S, St, Ft]),
        print_plan(P)
    ).
handle(2) :-
    nl, forall(sample(Id, Desc, _), format('  ~w~t~18|~w~n', [Id, Desc])),
    prompt_term('Sample id', Id),
    (   sample(Id, Desc, G)
    ->  format('~n~w~n', [Desc]), show_plan(G)
    ;   format('  Unknown sample: ~w~n', [Id])
    ).
handle(3) :-
    findall(Id-G, sample(Id, _, G), Named),
    sort_loads(Named, Loads, _),
    nl, writeln('LAUNDRY LOADS'),
    forall(nth1(I, Loads, L),
           ( temp_label(L.temperature, TL),
             format('  Load ~w: ~w [~w] at ~w~n      ~w~n',
                    [I, L.label, L.color_group, TL, L.items]) )).
handle(6) :-
    nl, findall(T, clothing(T, _, _, _), Ts), format('  Clothing types: ~w~n', [Ts]),
    prompt_term('Clothing', Type),
    (   clothing(Type, Label, Fs, _)
    ->  format('~n~w (typical fabric ~w, light colour, normal soil) - effect of cloth quality:~n~n', [Label, Fs]),
        format('  ~w~t~38|~w~t~58|~w~t~72|~w~n', ['QUALITY', 'WASH', 'TEMP', 'DRYING']),
        forall(quality(Q, QL, _),
               ( clothing_plan(Type, Q, default, light, normal, [], [], P),
                 format('  ~w~t~38|~w~t~58|~w~t~72|~w~n',
                        [QL, P.wash.code, P.temperature.label, P.drying.code]) ))
    ;   format('  Unknown clothing type: ~w~n', [Type])
    ).
handle(5) :-
    nl, writeln('WASHING MACHINE OR KUSOT? (typical fabric of each clothing type)'),
    forall(member(V-Title, [washing_machine-'PWEDE SA WASHING MACHINE',
                            kusot-'KUSOT RA (hand wash only)',
                            dry_clean-'DRY CLEAN ONLY']),
           ( format('~n~w~n', [Title]),
             forall(quick_check(T, V, Why),
                    ( clothing(T, L, Fs, _),
                      format('  ~w~t~30|~w~n~t~32|~w~n', [L, Fs, Why]) )) )).
handle(4) :-
    nl, writeln('FABRICS'),
    forall(fabric(F, Fam, D), format('  ~w~t~12|(~w) ~w~n', [F, Fam, D])),
    findall(S, stain(S, _), Ss), format('~nSTAINS   ~w~n', [Ss]),
    findall(X, feature(X, _), Xs), format('FEATURES ~w~n', [Xs]).

% show_plan(+Garment): print a full recommendation, or the validation errors
show_plan(G) :-
    care_plan(G, P),
    nl,
    format('Prolog query: care_plan(~q, Plan).~n', [G]),
    print_plan(P).

print_plan(P) :-
    writeln('----------------------------------------------'),
    (   P.valid == false
    ->  writeln('INVALID INPUT - no recommendation produced:'),
        forall(member(E, P.errors), format('  x ~w~n', [E]))
    ;   (   get_dict(clothing_label, P, CL)
        ->  format('CLOTHING     ~w  (fabric: ~w)~n', [CL, P.fabrics_used])
        ;   true ),
        format('QUALITY      ~w~n', [P.quality.label]),
        format('~n>>> ~w~n    because: ~w~n~n', [P.verdict.label, P.verdict.reason]),
        show_line('WASH',        P.wash),
        show_line('HOW TO KUSOT', P.kusot),
        show_line('TEMPERATURE', P.temperature),
        show_line('DETERGENT',   P.detergent),
        show_line('BLEACH',      P.bleach),
        show_line('DRYING',      P.drying),
        show_line('IRONING',     P.ironing),
        format('LOAD GROUP   ~w~n', [P.load_group]),
        forall(member(SP, P.stains), show_stain(SP)),
        (   P.tips \== []
        ->  writeln('TIPS'), forall(member(T, P.tips), format('  - ~w~n', [T]))
        ;   true ),
        (   P.warnings \== []
        ->  writeln('WARNINGS'), forall(member(W, P.warnings), format('  ! ~w~n', [W]))
        ;   true )
    ),
    writeln('----------------------------------------------').

show_line(Title, D) :-
    format('~w~t~13|~w~n~t~13|because: ~w~n', [Title, D.label, D.reason]).

show_stain(SP) :-
    format('STAIN: ~w (~w)~n  ~w~n', [SP.stain, SP.type, SP.note]),
    (   SP.steps == []
    ->  writeln('  No safe home treatment.')
    ;   forall(nth1(I, SP.steps, Step), format('  ~w. ~w~n', [I, Step]))
    ),
    forall(member(Sk, SP.skipped), format('  (~w)~n', [Sk])).
