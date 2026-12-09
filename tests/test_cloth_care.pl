/*  test_cloth_care.pl - automated tests (SWI-Prolog plunit)

    Run from the project root:
        swipl -g run_tests -t halt tests/test_cloth_care.pl
*/

:- use_module(library(plunit)).
:- ensure_loaded('../src/prolog/rules').

:- begin_tests(cloth_care).

/* TC1 - Basic recommendation: white cotton, heavily soiled, no stains */
test(tc1_white_cotton_heavy) :-
    G = garment([cotton-100], white, heavy, [], []),
    wash_method(G, machine_normal, _),
    wash_temperature(G, 60, _),
    bleach(G, chlorine_or_oxygen, _),
    drying(G, tumble_normal, _),
    ironing(G, iron_high, _).

/* TC2 - Blend uses the MOST RESTRICTIVE fibre (recursion over the list) */
test(tc2_blend_most_restrictive) :-
    G = garment([cotton-60, wool-40], light, normal, [], []),
    wash_method(G, hand_wash, Reason),
    once(sub_atom(Reason, _, _, _, wool)),
    wash_temperature(G, 30, _),
    most_restrictive([cotton-60, wool-40], care, hand, wool).

/* TC3 - Protein stain lowers temperature and selects enzyme detergent */
test(tc3_protein_stain_cold_wash) :-
    G = garment([cotton-100], white, heavy, [blood], []),
    wash_temperature(G, 30, _),
    detergent(G, 'Biological (enzyme) detergent', _).

/* TC4 - Unsafe stain agents are skipped (negation): blood on wool */
test(tc4_unsafe_agents_skipped) :-
    G = garment([wool-100], light, normal, [blood], []),
    stain_plan(G, blood, Plan),
    length(Plan.steps, 2),
    length(Plan.skipped, 2),
    \+ safe_treatment(G, blood, enzyme_detergent),
    \+ safe_treatment(G, blood, hydrogen_peroxide).

/* TC5 - Backtracking enumerates every safe treatment for wine on linen */
test(tc5_backtracking_treatments, all(A == [cold_water, white_vinegar, oxygen_bleach])) :-
    safe_treatment(garment([linen-100], white, normal, [wine], []), wine, A).

/* TC6 - Leather: professional only and the stain has no safe home step */
test(tc6_leather_professional) :-
    G = garment([leather-100], dark, light, [grease], []),
    wash_method(G, dry_clean, _),
    wash_temperature(G, none, _),
    care_plan(G, P),
    P.stains = [S], S.steps == [],
    once(( member(W, P.warnings), sub_atom(W, _, _, _, 'No safe home treatment') )).

/* TC7 - Features change the decision: lined wool -> dry clean,
         embellished polyester -> gentle cycle and no dryer */
test(tc7_features) :-
    wash_method(garment([wool-100], dark, light, [], [lined]), dry_clean, _),
    G = garment([polyester-100], bright, light, [], [embellished]),
    wash_method(G, machine_gentle, _),
    drying(G, D, _), D \= tumble_low, D \= tumble_normal.

/* TC8 - Waterproof jacket: do not iron, dryer limited to low */
test(tc8_waterproof) :-
    G = garment([cotton-100], dark, normal, [], [waterproof]),
    ironing(G, do_not_iron, _),
    drying(G, tumble_low, _).

/* TC9 - Load sorting keeps whites and darks apart; invalid items are rejected */
test(tc9_sort_loads) :-
    Named = [ shirt-garment([cotton-100], white, normal, [], []),
              towel-garment([cotton-100], white, heavy,  [], []),
              jeans-garment([cotton-100], dark,  normal, [], []),
              broken-garment([cotton-50], dark, normal, [], []) ],
    sort_loads(Named, Loads, Rejected),
    length(Loads, 2),
    once(( member(L, Loads), L.color_group == whites )),
    msort(L.items, [shirt, towel]),
    Rejected = [R], R.item == broken.

/* TC10 - INVALID INPUT: percentages do not total 100 */
test(tc10_invalid_percent_total) :-
    care_plan(garment([cotton-60, polyester-30], white, normal, [], []), P),
    P.valid == false,
    P.errors == ['Fabric percentages add up to 90%, not 100%'].

/* TC11 - INVALID INPUT: unknown fabric, colour and stain all reported */
test(tc11_invalid_multiple_errors) :-
    validate(garment([velvetine-100], purple, normal, [ketchup], []), Errors),
    length(Errors, 3).

/* TC12 - INVALID INPUT: an unsuccessful query simply fails */
test(tc12_no_such_stain, [fail]) :-
    stain_plan(garment([cotton-100], white, normal, [], []), ketchup, _).

/* ---------- Clothing types: washing machine or kusot? ---------- */

/* TC13 - T-shirt, maong and towel may go in the washing machine */
test(tc13_machine_ok_types) :-
    forall(member(T, [tshirt, maong, towel, uniform]),
           quick_check(T, washing_machine, _)).

/* TC14 - Bra (underwire) is kusot only, kusot gently, dry flat */
test(tc14_bra_kusot) :-
    clothing_plan(bra, P),
    P.verdict.code == kusot,
    P.kusot.code == gentle_kusot,
    P.drying.code == dry_flat.

/* TC15 - Barong (pina) is kusot only: soak and squeeze, never bleach */
test(tc15_barong_soak_and_squeeze) :-
    clothing_plan(barong, P),
    P.verdict.code == kusot,
    P.kusot.code == soak_and_squeeze,
    P.bleach.code == none.

/* TC16 - The same clothing type changes verdict with the fabric:
          acrylic sweater -> machine (gentle), wool sweater -> kusot */
test(tc16_fabric_changes_verdict) :-
    clothing_plan(sweater, [acrylic-100], dark, normal, [], [], P1),
    P1.verdict.code == washing_machine,
    clothing_plan(sweater, [wool-100], dark, normal, [], [], P2),
    P2.verdict.code == kusot.

/* TC17 - Lists of kusot-only and dry-clean-only clothing */
test(tc17_kusot_and_dry_clean_lists) :-
    kusot_only_types(K), msort(K, [barong, bra, filipiniana, swimsuit]),
    dry_clean_types(D),  msort(D, [blazer, leather_jacket]).

/* TC18 - INVALID: unknown clothing type */
test(tc18_unknown_clothing_type) :-
    clothing_plan(spaceship, P),
    P.valid == false,
    P.errors == ['Unknown clothing type: spaceship'].

/* TC19 - can_machine_wash/1 fails for a swimsuit (negative case) */
test(tc19_swimsuit_not_machine, [fail]) :-
    clothing_garment(swimsuit, default, bright, normal, [], [], G),
    can_machine_wash(G).

/* ---------- Cloth quality (kalidad sa tela) ---------- */

/* TC20 - Fragile cloth turns a machine-washable T-shirt into kusot only */
test(tc20_fragile_becomes_kusot) :-
    clothing_plan(tshirt, good, default, light, normal, [], [], P1),
    P1.verdict.code == washing_machine,
    clothing_plan(tshirt, fragile, default, light, normal, [], [], P2),
    P2.verdict.code == kusot,
    P2.kusot.code == soak_and_squeeze,
    P2.bleach.code == none.

/* TC21 - Worn cloth: gentle cycle and the dryer limited to low */
test(tc21_worn_gentle) :-
    G = garment([cotton-100], light, normal, [], [worn]),
    wash_method(G, machine_gentle, _),
    drying(G, tumble_low, _).

/* TC22 - New coloured cloth: cold wash, wash-alone load, bleed warning */
test(tc22_new_colored_wash_alone) :-
    G = garment([cotton-100], dark, normal, [], [new]),
    wash_temperature(G, 30, _),
    load_group(G, darks_wash_alone),
    care_plan(G, P),
    once(( member(W, P.warnings), sub_atom(W, _, _, _, 'Dye may bleed') )).

/* TC23 - Two new dark shirts are NOT put in the same load */
test(tc23_wash_alone_separate_loads) :-
    sort_loads([a-garment([cotton-100], dark, normal, [], [new]),
                b-garment([cotton-100], dark, normal, [], [new])], Loads, []),
    length(Loads, 2).

/* TC24 - Fragile cloth: peroxide is skipped for a blood stain */
test(tc24_fragile_skips_peroxide) :-
    \+ safe_treatment(garment([cotton-100], white, normal, [blood], [fragile]),
                      blood, hydrogen_peroxide).

/* TC25 - INVALID: unknown quality, and two qualities at once */
test(tc25_invalid_quality) :-
    clothing_plan(tshirt, bago, default, light, normal, [], [], P),
    P.valid == false,
    validate(garment([cotton-100], white, normal, [], [new, worn]), E),
    E == ['Give only one cloth quality, not [new,worn]'].

/* TC26 - cut-fail: can_machine_wash/1 agrees with the verdict for every type */
test(tc26_cut_fail_matches_verdict) :-
    forall(clothing(T, _, _, _),
           ( clothing_garment(T, default, light, normal, [], [], G),
             machine_verdict(G, V, _, _),
             (   can_machine_wash(G) -> V == washing_machine ; V \== washing_machine ) )).

:- end_tests(cloth_care).