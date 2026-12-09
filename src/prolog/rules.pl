/*  rules.pl
    Cloth Care Recommendation System - REASONING RULES

    Load this file in SWI-Prolog to query the system directly:
        $ swipl src/prolog/rules.pl
        ?- care_plan(garment([cotton-100], white, normal, [coffee], []), Plan).

    Main entry points
        validate/2         - check a garment description, list all errors
        care_plan/2        - full recommendation (as a dict) with explanations
        wash_method/3      - machine_normal | machine_gentle | hand_wash | dry_clean
        wash_temperature/3 - safe water temperature and why
        stain_plan/3       - safe stain-removal steps, skipped agents and why
        sort_loads/3       - group several garments into compatible laundry loads

    Logic programming concepts used
        * knowledge representation   (knowledge_base.pl)
        * unification / pattern matching on garment(...) terms
        * recursion                  (most_restrictive/3, percent_total/2, add_to_load/4)
        * backtracking + findall     (stain_plan/3, tips, warnings, validation errors)
        * negation as failure        (\+ agent_unsafe/3, \+ fabric/3, \+ bleach_ok/2)
        * cut                        (ordered decision rules: garment_level/3, detergent/3 ...)
        * cut-fail                   (can_machine_wash/1)
        * list processing            (blends, stain lists, load grouping)
*/

:- ensure_loaded(knowledge_base).

/* ==================================================================
   1. SMALL HELPERS
   ================================================================== */

% has_family(+Fabrics, ?Family): the blend contains a fibre of this family.
has_family(Fabrics, Family) :-
    member(F-_, Fabrics),
    fabric(F, Family, _), !.

has_protein_fibre(Fabrics) :- has_family(Fabrics, protein).

% has_stain_type(+Stains, ?Type)
has_stain_type(Stains, Type) :-
    member(S, Stains),
    stain(S, Type), !.

% garment_quality(+Features, -Quality): the quality written in the features (default good)
garment_quality(Ft, Q) :- is_list(Ft), member(Q, Ft), quality(Q, _, _), !.
garment_quality(_, good).

fabric_names(Fabrics, Names) :- findall(F, member(F-_, Fabrics), Names).

% percent_total(+Fabrics, -Total)  - recursive sum of the percentages.
percent_total([], 0).
percent_total([_-P|Rest], Total) :-
    percent_total(Rest, Sub),
    Total is Sub + P.

% prop(+Property, +Fabric, -Value)  - uniform access to per-fabric limits.
prop(care,  F, V) :- care_level(F, V).
prop(temp,  F, V) :- max_wash_temp(F, V).
prop(dryer, F, V) :- dryer(F, V).
prop(iron,  F, V) :- iron(F, V).

/* most_restrictive(+Fabrics, +Property, -Value, -LimitingFabric)
   RECURSION over the blend: the garment must be treated according to
   its most delicate fibre (lowest rank). */
most_restrictive([F-_|Rest], Prop, V, Limiting) :-
    prop(Prop, F, V1),
    (   Rest == []
    ->  V = V1, Limiting = F                       % base case: one fibre left
    ;   most_restrictive(Rest, Prop, V2, F2),      % recursive case
        rank_value(Prop, V1, R1),
        rank_value(Prop, V2, R2),
        (   R1 =< R2
        ->  V = V1, Limiting = F
        ;   V = V2, Limiting = F2
        )
    ).

most_restrictive(Fabrics, Prop, V) :- most_restrictive(Fabrics, Prop, V, _).

% rank_value(+Prop, +Value, -Rank): temperatures rank by their own value
rank_value(temp, T, T) :- !.
rank_value(Prop, V, R) :- rank(Prop, V, R), !.   % each Prop-Value has one rank

% stricter(+Prop, +A, +B, -Stricter)
stricter(Prop, A, B, A) :- rank_value(Prop, A, RA), rank_value(Prop, B, RB), RA =< RB, !.
stricter(_, _, B, B).

/* ==================================================================
   2. VALIDATION  (backtracking collects EVERY error)
   ================================================================== */

validate(garment(Fabrics, Color, Soil, Stains, Features), Errors) :- !,
    G = garment(Fabrics, Color, Soil, Stains, Features),
    findall(Msg, invalid(G, Msg), Errors).
validate(_, ['Input must have the form garment(Fabrics, Color, Soil, Stains, Features)']).

invalid(garment(Fs, _, _, _, _), 'Fabrics must be a list such as [cotton-60, polyester-40]') :-
    \+ is_list(Fs).
invalid(garment([], _, _, _, _), 'At least one fabric is required').
invalid(garment(Fs, _, _, _, _), Msg) :-
    is_list(Fs), member(E, Fs), E \= _-_,
    format(atom(Msg), 'Fabric entry ~w must be written as fabric-percent', [E]).
invalid(garment(Fs, _, _, _, _), Msg) :-
    is_list(Fs), member(F-_, Fs), \+ fabric(F, _, _),
    format(atom(Msg), 'Unknown fabric: ~w', [F]).
invalid(garment(Fs, _, _, _, _), Msg) :-
    is_list(Fs), member(F-P, Fs),
    \+ (integer(P), P >= 1, P =< 100),
    format(atom(Msg), 'Percentage for ~w must be a whole number from 1 to 100 (got ~w)', [F, P]).
invalid(garment(Fs, _, _, _, _), Msg) :-
    is_list(Fs), forall(member(E, Fs), (E = _-P, number(P))),
    Fs \= [],
    percent_total(Fs, T), T =\= 100,
    format(atom(Msg), 'Fabric percentages add up to ~w%, not 100%', [T]).
invalid(garment(Fs, _, _, _, _), Msg) :-
    is_list(Fs), fabric_names(Fs, Names), msort(Names, Sorted),
    append(_, [F, F|_], Sorted),
    format(atom(Msg), 'Fabric ~w is listed more than once', [F]).
invalid(garment(_, C, _, _, _), Msg) :-
    \+ color(C, _, _, _),
    format(atom(Msg), 'Unknown colour: ~w (use white, light, bright or dark)', [C]).
invalid(garment(_, _, S, _, _), Msg) :-
    \+ soil(S, _, _),
    format(atom(Msg), 'Unknown soil level: ~w (use light, normal or heavy)', [S]).
invalid(garment(_, _, _, St, _), 'Stains must be a list, e.g. [coffee] or []') :-
    \+ is_list(St).
invalid(garment(_, _, _, St, _), Msg) :-
    is_list(St), member(S, St), \+ stain(S, _),
    format(atom(Msg), 'Unknown stain: ~w', [S]).
invalid(garment(_, _, _, _, Ft), 'Features must be a list, e.g. [knit] or []') :-
    \+ is_list(Ft).
invalid(garment(_, _, _, _, Ft), Msg) :-
    is_list(Ft), member(X, Ft), \+ feature(X, _), \+ quality(X, _, _),
    format(atom(Msg), 'Unknown feature or quality: ~w', [X]).
invalid(garment(_, _, _, _, Ft), Msg) :-
    is_list(Ft), findall(Q, (member(Q, Ft), quality(Q, _, _)), Qs),
    Qs = [_, _|_],
    format(atom(Msg), 'Give only one cloth quality, not ~w', [Qs]).

/* ==================================================================
   3. WASH METHOD  (ordered rules with CUT - first match wins)
   ================================================================== */

% garment_level(+Garment, -Level, -Reason)
garment_level(garment(Fs, _, _, _, _), professional, Reason) :-
    memberchk(leather-_, Fs), !,
    Reason = 'Contains leather, which must not be washed in water - use a leather specialist'.
garment_level(garment(Fs, _, _, _, Ft), professional, Reason) :-
    memberchk(lined, Ft),
    has_protein_fibre(Fs), !,
    Reason = 'Lined/structured wool or silk garment: water can shrink the shell and warp the lining'.
garment_level(garment(Fs, _, _, _, Ft), Level, Reason) :-
    hand_feature(X, Why),
    memberchk(X, Ft), !,
    most_restrictive(Fs, care, L0, _),
    stricter(care, L0, hand, Level),
    format(atom(Reason), 'Feature "~w": ~w', [X, Why]).
garment_level(garment(Fs, _, _, _, Ft), Level, Reason) :-
    most_restrictive(Fs, care, L0, Limiting),
    findall(L-Why, raise_level(Ft, L, Why), Raises),
    strictest_raise(Raises, L0, Level, RaiseWhy),
    (   Level \== L0
    ->  Reason = RaiseWhy
    ;   Fs = [_]
    ->  format(atom(Reason), '~w needs ~w care', [Limiting, Level])
    ;   forall(member(F-_, Fs), care_level(F, Level))
    ->  format(atom(Reason), 'Every fibre in the blend allows ~w care', [Level])
    ;   format(atom(Reason),
               '~w is the most delicate fibre in the blend and needs ~w care', [Limiting, Level])
    ).

% raise_level(+Features, -MinLevel, -Why): things that make the care stricter
raise_level(Ft, gentle, 'Embellishments need a gentle cycle to protect the decorations') :-
    memberchk(embellished, Ft).
raise_level(Ft, Level, Why) :-
    garment_quality(Ft, Q),
    quality_care(Q, Level),
    quality_why(Q, W),
    format(atom(Why), 'Cloth quality "~w": ~w', [Q, W]).

/* strictest_raise(+Raises, +Level0, -Level, -Why)
   RECURSION: keep the strictest of the fabric level and every raise. */
strictest_raise([], L0, L0, none).
strictest_raise([L-W|Rest], L0, Level, Why) :-
    strictest_raise(Rest, L0, L1, W1),
    rank_value(care, L, R), rank_value(care, L1, R1),
    (   R < R1 -> Level = L, Why = W ; Level = L1, Why = W1 ).

% hand_feature(Feature, Why) - features that rule out the washing machine
hand_feature(underwire,      'the wire bends and can puncture the drum; moulded cups lose shape').
hand_feature(swimwear,       'machine agitation and detergent destroy the elastic').
hand_feature(delicate_weave, 'sheer/lace/embroidered fabric snags and tears in a machine').

level_method(normal,       machine_normal).
level_method(gentle,       machine_gentle).
level_method(hand,         hand_wash).
level_method(professional, dry_clean).

method_label(machine_normal, 'Machine wash - normal cycle').
method_label(machine_gentle, 'Machine wash - gentle/delicate cycle').
method_label(hand_wash,      'Hand wash').
method_label(dry_clean,      'Professional / dry clean only').

% wash_method(+Garment, -Method, -Reason)
wash_method(G, Method, Reason) :-
    garment_level(G, Level, Reason),
    level_method(Level, Method).

/* ==================================================================
   4. WATER TEMPERATURE - minimum of every limit that applies
   ================================================================== */

% wash_temperature(+Garment, -Temp, -Reason)   Temp is a number or none
wash_temperature(G, none, 'No water wash - professional cleaning only') :-
    garment_level(G, professional, _), !.
wash_temperature(garment(Fs, C, S, St, Ft), Temp, Reason) :-
    most_restrictive(Fs, temp, TFabric, Limiting),
    color(C, _, TColor, _),
    soil(S, TSoil, _),
    (   has_stain_type(St, protein) -> TStain = 30 ; TStain = 60 ),
    garment_quality(Ft, Q),
    (   quality_temp(Q, TQual) -> true ; TQual = 60 ),
    format(atom(Qua), '~w cloth quality (~w C)', [Q, TQual]),
    Limits = [ TFabric-Fab, TColor-Col, TSoil-Soi, TStain-Sta, TQual-Qua ],
    format(atom(Fab), '~w fibre limit (~w C)', [Limiting, TFabric]),
    format(atom(Col), '~w colour limit (~w C)', [C, TColor]),
    format(atom(Soi), '~w soil level (~w C is enough)', [S, TSoil]),
    Sta = 'protein stain (hot water would set it)',
    pairs_keys(Limits, Temps),
    min_list(Temps, Temp),
    findall(Why, member(Temp-Why, Limits), Whys),
    atomic_list_concat(Whys, '; ', WhyText),
    format(atom(Reason), 'Limited by: ~w', [WhyText]).

temp_label(none, 'No water wash') :- !.
temp_label(T, Label) :- T =< 30, !, format(atom(Label), '~w C (cold)', [T]).
temp_label(T, Label) :- T =< 40, !, format(atom(Label), '~w C (warm)', [T]).
temp_label(T, Label) :- format(atom(Label), '~w C (hot)', [T]).

/* ==================================================================
   5. DETERGENT  (ordered rules with CUT)
   ================================================================== */

detergent(G, 'Not applicable', 'Cleaner chooses the solvent') :-
    garment_level(G, professional, _), !.
detergent(garment(Fs, _, _, _, _), 'Wool/silk detergent (enzyme-free, pH-neutral)',
          'Enzymes in regular detergent digest protein fibres such as wool and silk') :-
    has_protein_fibre(Fs), !.
detergent(garment(_, _, _, St, _), 'Biological (enzyme) detergent',
          'Enzymes break down the protein stain and the fabric is not a protein fibre') :-
    has_stain_type(St, protein), !.
detergent(garment(_, C, _, _, _), 'Colour-care detergent', 'Prevents fading of coloured fabric') :-
    memberchk(C, [dark, bright]), !.
detergent(_, 'Regular detergent', 'No special requirement').

/* ==================================================================
   6. BLEACH  (forall = "every fibre allows it", \+ = negation)
   ================================================================== */

bleach(G, none, 'Do not bleach - professional cleaning') :-
    garment_level(G, professional, _), !.
bleach(garment(_, _, _, _, Ft), none, 'Do not bleach: fragile fabric would tear or develop holes') :-
    garment_quality(Ft, fragile), !.
bleach(garment(Fs, white, _, _, Ft), oxygen_only,
       'Worn/low-grade fabric: chlorine weakens it further - use oxygen bleach only') :-
    garment_quality(Ft, Q), memberchk(Q, [worn, low_grade]),
    forall(member(F-_, Fs), bleach_ok(F, oxygen)), !.
bleach(garment(Fs, white, _, _, _), chlorine_or_oxygen,
       'White garment and every fibre tolerates chlorine bleach') :-
    forall(member(F-_, Fs), bleach_ok(F, chlorine)), !.
bleach(garment(Fs, _, _, _, _), oxygen_only, Reason) :-
    forall(member(F-_, Fs), bleach_ok(F, oxygen)), !,
    Reason = 'Only colour-safe oxygen bleach: chlorine would damage the fibre or colour'.
bleach(garment(Fs, _, _, _, _), none, Reason) :-
    member(F-_, Fs), \+ bleach_ok(F, oxygen), !,
    format(atom(Reason), 'Do not bleach: ~w is damaged by bleach', [F]).

bleach_label(chlorine_or_oxygen, 'Chlorine or oxygen bleach allowed').
bleach_label(oxygen_only,        'Oxygen (colour-safe) bleach only').
bleach_label(none,               'Do not bleach').

/* ==================================================================
   7. DRYING
   ================================================================== */

drying(G, professional, 'Handled by the professional cleaner') :-
    garment_level(G, professional, _), !.
drying(garment(Fs, _, _, _, Ft), Method, Reason) :-
    most_restrictive(Fs, dryer, D0, Limiting),
    (   member(X, [embellished, underwire, swimwear, delicate_weave]), memberchk(X, Ft)
    ->  D1 = none,
        format(atom(R1), 'feature "~w" must not go in a dryer', [X])
    ;   format(atom(R1), '~w allows dryer setting: ~w', [Limiting, D0]), D1 = D0
    ),
    (   memberchk(waterproof, Ft), D1 == normal
    ->  D2 = low, R2a = '; waterproof coating limits heat to low'
    ;   D2 = D1, R2a = ''
    ),
    garment_quality(Ft, Q),
    (   quality_dryer(Q, QMax), stricter(dryer, QMax, D2, D), D \== D2
    ->  format(atom(R2b), '; ~w cloth quality limits the dryer to: ~w', [Q, QMax])
    ;   D = D2, R2b = ''
    ),
    atom_concat(R2a, R2b, R2),
    (   D == none
    ->  air_method(Fs, Ft, Method, R3)
    ;   atom_concat(tumble_, D, Method), R3 = ''
    ),
    atomic_list_concat([R1, R2, R3], Reason).

% air_method(+Fabrics, +Features, -Method, -Reason)
air_method(Fs, Ft, dry_flat, '; dry flat so it keeps its shape') :-
    ( memberchk(knit, Ft) ; memberchk(underwire, Ft) ; memberchk(fragile, Ft)
    ; member(F-_, Fs), air_dry(F, flat) ), !.
air_method(Fs, _, line_dry_shade, '; hang in the shade, sunlight weakens/fades this fibre') :-
    member(F-_, Fs), air_dry(F, shade), !.
air_method(_, _, line_dry, '; line dry').

drying_label(tumble_normal,  'Tumble dry - normal heat').
drying_label(tumble_low,     'Tumble dry - low heat').
drying_label(dry_flat,       'Do not tumble dry - dry flat on a towel').
drying_label(line_dry_shade, 'Do not tumble dry - hang dry in the shade').
drying_label(line_dry,       'Do not tumble dry - line dry').
drying_label(professional,   'Professional cleaner handles drying').

/* ==================================================================
   8. IRONING
   ================================================================== */

ironing(G, professional, 'Leave pressing to the professional cleaner') :-
    garment_level(G, professional, _), !.
ironing(garment(_, _, _, _, Ft), do_not_iron, 'Heat destroys the waterproof coating') :-
    memberchk(waterproof, Ft), !.
ironing(garment(Fs, _, _, _, Ft), Setting, Reason) :-
    most_restrictive(Fs, iron, S0, Limiting),
    garment_quality(Ft, Q),
    (   quality_iron(Q, QMax), stricter(iron, QMax, S0, S), S \== S0
    ->  format(atom(Reason), '~w cloth quality limits the iron to: ~w', [Q, S])
    ;   S = S0,
        format(atom(Reason), '~w limits the iron to: ~w', [Limiting, S])
    ),
    (   S == none
    ->  Setting = do_not_iron
    ;   atom_concat(iron_, S, Setting)
    ).

ironing_label(iron_high,    'Iron - high heat (cotton/linen setting)').
ironing_label(iron_medium,  'Iron - medium heat').
ironing_label(iron_low,     'Iron - low heat').
ironing_label(do_not_iron,  'Do not iron').
ironing_label(professional, 'Professional pressing').

/* ==================================================================
   9. STAIN PLAN  (BACKTRACKING over treatment steps + NEGATION)
   ================================================================== */

% agent_unsafe(+Agent, +Garment, -Reason)
agent_unsafe(_, garment(Fs, _, _, _, _), 'leather must not be treated with water or chemicals at home') :-
    memberchk(leather-_, Fs).
agent_unsafe(Agent, garment(_, _, _, _, Ft), 'fragile fabric would weaken or tear') :-
    memberchk(Agent, [hydrogen_peroxide, oxygen_bleach, dry_brush, rubbing_alcohol]),
    garment_quality(Ft, fragile).
agent_unsafe(enzyme_detergent, garment(Fs, _, _, _, _), 'enzymes digest protein fibres (wool/silk/cashmere)') :-
    has_protein_fibre(Fs).
agent_unsafe(hydrogen_peroxide, garment(Fs, _, _, _, _), 'peroxide weakens protein fibres') :-
    has_protein_fibre(Fs).
agent_unsafe(hydrogen_peroxide, garment(_, C, _, _, _), 'peroxide can lighten coloured fabric') :-
    memberchk(C, [bright, dark]).
agent_unsafe(oxygen_bleach, garment(Fs, _, _, _, _), Reason) :-
    member(F-_, Fs), \+ bleach_ok(F, oxygen),
    format(atom(Reason), 'bleach damages ~w', [F]).
agent_unsafe(rubbing_alcohol, garment(Fs, _, _, _, _), 'alcohol dissolves acetate') :-
    memberchk(acetate-_, Fs).
agent_unsafe(rubbing_alcohol, garment(Fs, _, _, _, _), 'alcohol can strip dye from silk') :-
    memberchk(silk-_, Fs).
agent_unsafe(white_vinegar, garment(Fs, _, _, _, _), 'acid can mark acetate') :-
    memberchk(acetate-_, Fs).

/* stain_plan(+Garment, +Stain, -Plan)
   Plan = _{stain, type, note, steps:[...], skipped:[...]}  */
stain_plan(G, Stain, _{stain:Stain, type:Type, note:Note, steps:Steps, skipped:Skipped}) :-
    stain(Stain, Type),
    stain_type_note(Type, Note),
    findall(Instr,
            ( treatment_step(Type, _, Agent, Instr),
              \+ agent_unsafe(Agent, G, _) ),
            Steps),
    findall(Txt,
            ( treatment_step(Type, _, Agent, _),
              once(agent_unsafe(Agent, G, Why)),
              agent(Agent, AName),
              format(atom(Txt), 'Skipped ~w: ~w', [AName, Why]) ),
            Skipped).

% safe_treatment(+Garment, +Stain, -Agent)  - nondeterministic: try ;
safe_treatment(G, Stain, Agent) :-
    stain(Stain, Type),
    treatment_step(Type, _, Agent, _),
    \+ agent_unsafe(Agent, G, _).

/* ==================================================================
   10. TIPS AND WARNINGS  (findall over every rule that fires)
   ================================================================== */

tip(G, 'Wash inside out to reduce fading and pilling') :-
    G = garment(_, C, _, _, _), memberchk(C, [dark, bright]),
    \+ garment_level(G, professional, _).
tip(G, 'Place in a mesh laundry bag') :-
    garment_level(G, Level, _), memberchk(Level, [gentle]).
tip(garment(_, _, _, _, Ft), 'Worn cloth: wash inside out and less often to slow fading and pilling') :-
    garment_quality(Ft, worn).
tip(G, 'Place in a mesh laundry bag') :-
    G = garment(_, _, _, _, Ft), memberchk(embellished, Ft),
    \+ garment_level(G, gentle, _).
tip(G, 'Do not wring or twist; roll in a towel to press out water') :-
    garment_level(G, hand, _).
tip(G, 'Pre-soak 30 minutes before washing') :-
    G = garment(_, _, heavy, _, _), \+ garment_level(G, professional, _).
tip(garment(_, _, _, _, Ft), 'Bulky item: do not overload the machine - leave room for it to move') :-
    memberchk(bulky, Ft).
tip(garment(_, _, _, _, Ft), 'Skip fabric softener - it clogs waterproof membranes') :-
    memberchk(waterproof, Ft).
tip(garment(Fs, _, _, _, _), 'Use a pressing cloth when ironing protein fibres') :-
    has_protein_fibre(Fs), \+ memberchk(leather-_, Fs).
tip(G, 'Test stain treatments on a hidden seam first') :-
    G = garment(_, _, _, St, _), St \= [], \+ garment_level(G, professional, _).
tip(G, 'Treat stains BEFORE washing; check they are gone before drying') :-
    G = garment(_, _, _, St, _), St \= [], \+ garment_level(G, professional, _).

warning(garment(_, C, _, _, Ft), 'Dye may bleed: wash ALONE for the first washes - ayaw isagol sa uban') :-
    garment_quality(Ft, Q), bleeds_dye(Q), C \== white.
warning(garment(Fs, _, _, _, Ft), 'New cotton/linen/rayon may shrink - wash cold and avoid a hot dryer') :-
    garment_quality(Ft, new),
    member(F-_, Fs), memberchk(F, [cotton, linen, rayon, denim]), !.
warning(garment(_, _, _, _, Ft), 'Fragile cloth: sew (tahia) holes and loose seams BEFORE washing') :-
    garment_quality(Ft, fragile).
warning(garment(_, _, _, _, Ft), 'Low-grade dye: test first - rub a wet white cloth on a hidden part') :-
    garment_quality(Ft, low_grade).
warning(G, 'Heavily soiled delicate item - consider professional cleaning') :-
    G = garment(_, _, heavy, _, _), garment_level(G, hand, _).
warning(garment(_, bright, _, _, _), 'Bright colours may bleed - wash separately for the first few washes').
warning(G, Msg) :-
    G = garment(_, _, _, St, _),
    member(S, St),
    \+ safe_treatment(G, S, _),
    format(atom(Msg), 'No safe home treatment for ~w on this garment - point it out to a cleaner', [S]).
warning(garment(Fs, white, _, _, _), 'Spandex yellows with chlorine bleach - keep to oxygen bleach') :-
    memberchk(spandex-_, Fs).

/* ==================================================================
   10b. WASHING MACHINE OR KUSOT (hand wash)?
   ================================================================== */

% machine_verdict(+Garment, -Verdict, -Label, -Reason)
%   Verdict: washing_machine | kusot | dry_clean
machine_verdict(G, Verdict, Label, Reason) :-
    wash_method(G, Method, Reason),
    verdict_of(Method, Verdict, Label).

verdict_of(machine_normal, washing_machine,
           'Washing machine OK - normal cycle (Pwede sa washing machine)').
verdict_of(machine_gentle, washing_machine,
           'Washing machine OK - gentle cycle only, inside a laundry net (Pwede, pero gentle cycle lang)').
verdict_of(hand_wash,      kusot,
           'Hand wash only - NOT in the washing machine (Kusot ra, dili pwede sa washing machine)').
verdict_of(dry_clean,      dry_clean,
           'Do not wash in water - bring to a dry cleaner (Dili labhan sa tubig, dalha sa dry cleaner)').

/* can_machine_wash(+Garment) - CUT-FAIL pattern ("negation by cut and fail"):
   as soon as ONE reason that blocks the washing machine is found, commit (!)
   and fail. If no blocker exists, the second clause succeeds. */
can_machine_wash(G) :-
    machine_blocker(G, _), !, fail.
can_machine_wash(_).

% machine_blocker(+Garment, -Why): reasons a garment may not go in a machine
machine_blocker(G, Why) :- garment_level(G, hand, Why).
machine_blocker(G, Why) :- garment_level(G, professional, Why).

/* kusot_style(+Garment, -Code, -Label, -Reason)
   HOW to hand wash (kusot) the garment - also useful when there is no machine. */
kusot_style(G, not_applicable, 'Do not hand wash (Ayaw kusota)', 'Professional cleaning only') :-
    garment_level(G, professional, _), !.
kusot_style(garment(Fs, _, _, _, Ft), soak_and_squeeze,
            'Soak and gently squeeze only - do not rub or brush (Ihumol ug pislita lang, ayaw kusota og kusog)',
            Reason) :-
    (   has_protein_fibre(Fs), Why = 'protein fibres felt and break when rubbed'
    ;   member(F-_, Fs), memberchk(F, [pina, jusi, rayon, acetate]),
        format(atom(Why), '~w is weak when wet and tears when rubbed', [F])
    ;   memberchk(delicate_weave, Ft), Why = 'the delicate weave tears when rubbed'
    ;   garment_quality(Ft, fragile), Why = 'fragile (thin/old) fabric tears when rubbed'
    ), !,
    Reason = Why.
kusot_style(garment(_, _, _, _, Ft), gentle_kusot,
            'Kusot gently by hand - do not twist or wring (Kusota og hinay, ayaw pugai)',
            Reason) :-
    member(X, [underwire, swimwear, embellished, knit, worn, low_grade]), memberchk(X, Ft), !,
    format(atom(Reason), 'feature "~w" loses its shape if twisted', [X]).
kusot_style(_, normal_kusot,
            'Normal kusot is fine; a soft brush may be used on collar and underarms (Pwede kusoton og normal)',
            'Sturdy fibres tolerate rubbing').

/* ==================================================================
   11. FULL CARE PLAN
   ================================================================== */

% care_plan(+Garment, -Plan)
care_plan(G, Plan) :-
    validate(G, Errors),
    (   Errors == []
    ->  build_plan(G, Plan)
    ;   Plan = _{valid:false, errors:Errors}
    ).

build_plan(G, Plan) :-
    G = garment(_, _, _, Stains, _),
    wash_method(G, M, MR),            method_label(M, ML),
    wash_temperature(G, T, TR),       temp_label(T, TL),
    detergent(G, D, DR),
    bleach(G, B, BR),                 bleach_label(B, BL),
    drying(G, Dr, DrR),               drying_label(Dr, DrL),
    ironing(G, I, IR),                ironing_label(I, IL),
    maplist(stain_plan(G), Stains, StainPlans),
    findall(Tp, tip(G, Tp), Tips0),     list_to_set(Tips0, Tips),
    findall(W,  warning(G, W), Warn0),  list_to_set(Warn0, Warnings),
    load_group(G, Group),
    G = garment(_, _, _, _, Ft),
    garment_quality(Ft, Q), quality(Q, QL, QD),
    machine_verdict(G, V, VL, VR),
    kusot_style(G, K, KL, KR),
    Plan = _{ valid:true,
              load_group:Group,
              quality:    _{code:Q,  label:QL,  reason:QD},
              verdict:    _{code:V,  label:VL,  reason:VR},
              kusot:      _{code:K,  label:KL,  reason:KR},
              wash:       _{code:M,  label:ML,  reason:MR},
              temperature:_{code:T,  label:TL,  reason:TR},
              detergent:  _{code:D,  label:D,   reason:DR},
              bleach:     _{code:B,  label:BL,  reason:BR},
              drying:     _{code:Dr, label:DrL, reason:DrR},
              ironing:    _{code:I,  label:IL,  reason:IR},
              stains:StainPlans,
              tips:Tips,
              warnings:Warnings }.

/* ==================================================================
   11b. CLOTHING TYPES (klase sa sinina)
   ================================================================== */

/* clothing_garment(+Type, +Fabrics, +Color, +Soil, +Stains, +ExtraFeatures, -Garment)
   Fabrics may be the atom `default` to use the typical fabric of the type.
   The type's implied features are always added (union keeps no duplicates). */
clothing_garment(Type, Fabrics0, Color, Soil, Stains, Extra,
                 garment(Fabrics, Color, Soil, Stains, Features)) :-
    clothing(Type, _, Typical, Implied),
    (   Fabrics0 == default -> Fabrics = Typical ; Fabrics = Fabrics0 ),
    (   is_list(Extra) -> union(Implied, Extra, Features) ; Features = Extra ).

% clothing_plan(+Type, +Fabrics, +Color, +Soil, +Stains, +ExtraFeatures, -Plan)
% clothing_plan(+Type, +Quality, +Fabrics, +Color, +Soil, +Stains, +ExtraFeatures, -Plan)
clothing_plan(Type, Quality, _, _, _, _, _, _{valid:false, errors:Errors}) :-
    findall(M, ( \+ clothing(Type, _, _, _),
                 format(atom(M), 'Unknown clothing type: ~w', [Type])
               ; \+ quality(Quality, _, _),
                 format(atom(M), 'Unknown cloth quality: ~w (use new, good, worn, fragile or low_grade)', [Quality]) ),
            Errors),
    Errors \== [], !.
clothing_plan(Type, Quality, Fabrics, Color, Soil, Stains, Extra0, Plan) :-
    (   Quality == good -> Extra = Extra0
    ;   is_list(Extra0) -> Extra = [Quality|Extra0]
    ;   Extra = Extra0
    ),
    clothing_plan(Type, Fabrics, Color, Soil, Stains, Extra, Plan).

% clothing_plan/7: same, quality given inside the features (or good)
clothing_plan(Type, _, _, _, _, _, _{valid:false, errors:[Msg]}) :-
    \+ clothing(Type, _, _, _), !,
    format(atom(Msg), 'Unknown clothing type: ~w', [Type]).
clothing_plan(Type, Fabrics, Color, Soil, Stains, Extra, Plan) :-
    clothing_garment(Type, Fabrics, Color, Soil, Stains, Extra, G),
    clothing(Type, Label, _, _),
    care_plan(G, P0),
    (   P0.valid == true
    ->  findall(T, clothing_tip(Type, T), TypeTips),
        append(TypeTips, P0.tips, Tips),
        G = garment(Fs, _, _, _, Ft),
        findall(A, ( member(F-P, Fs), format(atom(A), '~w% ~w', [P, F]) ), Used),
        Plan = P0.put(_{clothing:Type, clothing_label:Label, tips:Tips,
                        fabrics_used:Used, features_used:Ft})
    ;   Plan = P0.put(_{clothing:Type, clothing_label:Label})
    ).

% clothing_plan(+Type, -Plan): quick version - typical fabric, light colour,
% normal soil, no stains
clothing_plan(Type, Plan) :-
    clothing_plan(Type, default, light, normal, [], [], Plan).

/* quick_check(?Type, -Verdict, -Reason)
   "Pwede ba sa washing machine?" for a clothing type with its typical fabric.
   Backtracks over every clothing type when Type is unbound. */
quick_check(Type, Verdict, Reason) :-
    quick_check(Type, good, Verdict, Reason).

% quick_check(?Type, +Quality, -Verdict, -Reason): same check for a given cloth quality
quick_check(Type, Quality, Verdict, Reason) :-
    clothing(Type, _, _, _),
    quality(Quality, _, _),
    (   Quality == good -> Ft = [] ; Ft = [Quality] ),
    clothing_garment(Type, default, light, normal, [], Ft, G),
    machine_verdict(G, Verdict, _, Reason).

% machine_washable_types(-Types) / kusot_only_types(-Types)
machine_washable_types(Ts) :- findall(T, quick_check(T, washing_machine, _), Ts).
kusot_only_types(Ts)       :- findall(T, quick_check(T, kusot, _), Ts).
dry_clean_types(Ts)        :- findall(T, quick_check(T, dry_clean, _), Ts).

/* ==================================================================
   12. LAUNDRY LOAD SORTING  (recursive grouping)
   ================================================================== */

% load_group(+Garment, -Group)
load_group(garment(_, C, _, _, Ft), Group) :-
    color(C, G0, _, _),
    (   C \== white, garment_quality(Ft, Q), bleeds_dye(Q)
    ->  atom_concat(G0, '_wash_alone', Group)      % e.g. darks_wash_alone
    ;   Group = G0
    ).

% load_key(+Garment, -Key)  garments with the same key can share a wash
load_key(G, dry_clean-any_colour) :- wash_method(G, dry_clean, _), !.
load_key(G, Method-Group)   :- wash_method(G, Method, _), load_group(G, Group).

/* sort_loads(+NamedGarments, -Loads, -Rejected)
   NamedGarments: [Name-garment(...), ...]
   Loads: list of _{method, color_group, temperature, items}
   Rejected: invalid garments with their errors */
sort_loads(Named, Loads, Rejected) :-
    partition(valid_named, Named, Valid, Invalid),
    findall(_{item:N, errors:E}, (member(N-G, Invalid), validate(G, E)), Rejected),
    group_loads(Valid, Groups),
    maplist(load_dict, Groups, Loads).

valid_named(_-G) :- validate(G, []).

group_loads([], []).
group_loads([Name-G|Rest], Loads) :-
    group_loads(Rest, Loads0),
    load_key(G, Key0),
    (   Key0 = Method-Group, sub_atom(Group, _, _, 0, '_wash_alone')
    ->  Key = Method-Group-Name          % dye may bleed: this item gets its own load
    ;   Key = Key0
    ),
    wash_temperature(G, T, _),
    add_to_load(Loads0, Key, Name-T, Loads).

% add_to_load(+Loads0, +Key, +Item, -Loads)  - recursive insert into a group
% (the list is the first argument so first-argument indexing keeps it deterministic)
add_to_load([], Key, Item, [load(Key, [Item])]).
add_to_load([load(Key, Items)|Rest], Key, Item, [load(Key, [Item|Items])|Rest]) :- !.
add_to_load([L|Rest], Key, Item, [L|Rest1]) :-
    add_to_load(Rest, Key, Item, Rest1).

% the whole load is washed at the coolest temperature any item allows
load_dict(load(Method-Group-_Alone, Items), D) :- !,
    load_dict(load(Method-Group, Items), D).
load_dict(load(Method-Group, Items), _{method:Method, label:Label, color_group:Group,
                                       temperature:T, items:Names}) :-
    method_label(Method, Label),
    pairs_keys_values(Items, Names, Temps),
    (   memberchk(none, Temps) -> T = none ; min_list(Temps, T) ).

/* ==================================================================
   13. SAMPLE GARMENTS (for demos and tests)
   ================================================================== */

% sample(Id, Description, Garment)
sample(white_tshirt,  'White cotton T-shirt with sweat marks',
       garment([cotton-100], white, heavy, [sweat], [])).
sample(silk_blouse,   'Light silk blouse with a wine spot',
       garment([silk-100], light, light, [wine], [])).
sample(wool_sweater,  'Dark wool/nylon knitted sweater',
       garment([wool-80, nylon-20], dark, normal, [], [knit])).
sample(stretch_jeans, 'Muddy dark stretch jeans',
       garment([cotton-98, spandex-2], dark, heavy, [mud, grass], [])).
sample(wool_blazer,   'Lined wool blazer',
       garment([wool-100], dark, light, [], [lined])).
sample(rain_jacket,   'Bright nylon rain jacket',
       garment([nylon-100], bright, normal, [mud], [waterproof])).
sample(sequin_top,    'Sequined polyester party top with makeup',
       garment([polyester-95, spandex-5], bright, light, [makeup], [embellished])).
sample(leather_jacket,'Leather jacket with a grease mark',
       garment([leather-100], dark, light, [grease], [])).
sample(linen_shirt,   'White linen shirt with coffee',
       garment([linen-100], white, normal, [coffee], [])).
sample(rayon_dress,   'Bright rayon summer dress with ink',
       garment([rayon-100], bright, normal, [ink], [])).