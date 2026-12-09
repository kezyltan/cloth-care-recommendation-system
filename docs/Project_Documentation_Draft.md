# Cloth Care Recommendation System – Project Documentation (draft)

*IT 405 Logic Programming · Final Group Project. Copy this content into the instructor's documentation template and save it as `docs/Project_Documentation.pdf`.*

---

## 1. Project overview

**Problem.** Many clothes are damaged because people do not know whether a piece can go in the washing machine or should be kusot ra (hand washed only). A bra's underwire can bend and damage the machine, a piña barong can tear, and a new maong can bleed dye onto a load of white shirts. The right care also depends on the **condition of the cloth**: a worn or thin shirt needs gentler handling than a new one. Care labels are often missing or faded, especially on ukay-ukay and older clothes.

**Purpose.** The Cloth Care Recommendation System is a rule-based expert system built in SWI-Prolog. The user picks the type of clothing and the cloth quality, then gives the fabric, colour, soil level and stains. The system answers **"washing machine or kusot?"** and returns a complete care plan with a reason for every decision.

**Objectives**
1. Decide, for each type of clothing, fabric and cloth quality, whether it may be machine washed, must be kusot (hand washed), or needs dry cleaning, and explain why.
2. Derive the remaining care steps from Prolog rules: how to kusot, water temperature, detergent, bleach, drying, ironing, and safe stain treatments.
3. Validate the input and group several garments into compatible laundry loads.

**Key features:**
- 24 clothing types, including barong, Filipiniana and maong
- 5 cloth qualities: new, good, worn, fragile and low-grade
- 15 fabrics, including piña and jusi
- the washing machine or kusot verdict
- kusot technique
- wash, dry, iron and bleach decisions
- stain removal for 14 stains
- tips and warnings
- load sorting, where new coloured items are washed alone
- input validation
- a console interface and a web interface

**Intended users:** students in dormitories or boarding houses, households, and laundry-shop staff.

## 2. Implementation & Prolog logic

**Tools and stack:** SWI-Prolog 9 (reasoning, HTTP/JSON server, plunit tests), HTML/CSS/JavaScript (web interface only), and GitHub.

**Architecture / flow**

```
User ──► Console (main.pl) ──────────────┐
                                          ├──► rules.pl (reasoning) ──► knowledge_base.pl (facts)
User ──► Web page (index.html) ─► server.pl (JSON API) ─┘
                                        ◄── verdict + care plan + reasons
```

The web page only collects input and displays the results. All decisions come from `clothing_plan/8`, `care_plan/2` and `sort_loads/3`.

**Knowledge base (facts).** The knowledge base holds:
- `clothing/4`: each clothing type, with its typical fabric and implied features
- `quality/3`: each cloth quality
- the effects of each quality: `quality_care/2`, `quality_temp/2`, `quality_dryer/2` and `quality_iron/2`
- the limits of each fabric: care level, maximum temperature, dryer, iron and bleach
- stains and their treatment steps

**Important predicates**

| Predicate | What it does |
|---|---|
| `machine_verdict/4` | Returns the final answer: `washing_machine`, `kusot` or `dry_clean`, with the reason. |
| `garment_level/3` | Ordered rules with cut: leather → dry clean, lined wool → dry clean, a hand-wash feature (underwire, swimwear, delicate weave) → kusot. Otherwise the care level comes from the most delicate fibre, raised by the cloth quality or by embellishments. |
| `most_restrictive/4` and `strictest_raise/4` | Recursion. The first walks the fabric blend to find the most delicate fibre. The second combines all the "raises" (from quality and features) into the strictest care level. |
| `kusot_style/4` | Decides how to hand wash: normal kusot, gentle kusot, or soak and squeeze only. |
| `stain_plan/3` / `safe_treatment/3` | Backtracking over treatment steps, with negation (`\+ agent_unsafe/3`) to drop unsafe agents. For example, peroxide is skipped on wool or on fragile cloth. |
| `quick_check/3,4` | "Washing machine or kusot?" for a clothing type at a given quality. It backtracks over all 24 types. |
| `sort_loads/3` | Groups garments into loads by wash method and colour group. New or low-grade coloured items each get their own load. |

**Representative rule** (combining quality and features with recursion):

```prolog
garment_level(garment(Fs, _, _, _, Ft), Level, Reason) :-
    most_restrictive(Fs, care, L0, _),               % most delicate fibre
    findall(L-Why, raise_level(Ft, L, Why), Raises),  % quality/feature raises
    strictest_raise(Raises, L0, Level, Reason).       % keep the strictest

raise_level(Ft, Level, Why) :-
    garment_quality(Ft, Q), quality_care(Q, Level), quality_why(Q, Why).
```

**Representative queries**

```prolog
?- quick_check(bra, V, Why).
V = kusot,
Why = 'Feature "underwire": the wire bends and can puncture the drum; ...'.

?- quick_check(tshirt, fragile, V, Why).
V = kusot,
Why = 'Cloth quality "fragile": thin or damaged fabric tears in a washing machine'.
```

## 3. How to run & test results

**Run steps**
1. Install SWI-Prolog 9 or later.
2. Clone the repository and `cd` into it.
3. Start the program in one of these ways:
   - Console: `swipl src/prolog/main.pl`
   - Web: `swipl src/prolog/server.pl`, then open `http://localhost:8080`
   - Direct queries: `swipl src/prolog/rules.pl`
4. Run the tests: `swipl -g run_tests -t halt tests/test_cloth_care.pl`. The output should say *All 25 tests passed*.

**Test cases** (25 automated tests; selected below, full table in `tests/TEST_CASES.md`)

| # | Input | Expected | Actual |
|---|---|---|---|
| 2 | 60% cotton / 40% wool | Hand wash (because of wool), 30 °C | Pass |
| 3 | White cotton + blood stain | 30 °C (stain overrides 60 °C), enzyme detergent | Pass |
| 14 | Bra (underwire) | Kusot ra, gentle kusot, dry flat | Pass |
| 15 | Barong (piña) | Kusot ra, soak and squeeze, no bleach | Pass |
| 20 | T-shirt, good vs fragile quality | Good → washing machine; fragile → kusot | Pass |
| 23 | Two new dark shirts | Separate loads (dye may bleed) | Pass |
| 10 | **Invalid:** cotton 60 + polyester 30 | "Fabric percentages add up to 90%, not 100%" | Pass |
| 25 | **Invalid:** quality `bago`, or two qualities | `valid:false` with an error message | Pass |
| 19 | **Unsuccessful:** `can_machine_wash` for a swimsuit | Query fails (`false`) | Pass |

**Screenshots:** `assets/screenshots/web_kusot_bra.png`, `web_fragile_tshirt_kusot.png`, `web_machine_maong_new.png`, `web_invalid_and_loads.png`, and the console transcript `console_demo.txt`.

## 4. Team contributions & sources

| Member | Tasks |
|---|---|
| _Name 1_ | Wash method, washing-machine/kusot verdict, blend rules |
| _Name 2_ | Knowledge base: fabrics, clothing types, cloth quality facts |
| _Name 3_ | Stain plans, kusot style, tips, warnings and validation |
| _Name 4_ | HTTP server and web frontend |
| _Name 5_ | Console UI, load sorting, tests and documentation |

**GitHub:** https://github.com/<your-group>/cloth-care-recommendation-system

**References**
- SWI-Prolog Reference Manual: HTTP server library, dicts, and plunit. https://www.swi-prolog.org/
- ASTM D5489 / ISO 3758: textile care-labelling symbols (basis for the temperature, bleach, dry and iron levels).
- General fibre-care and stain-removal guidance from extension services (university cooperative-extension laundry guides).
- IT 405 reference handout: the expert-system projects were studied for structure. No code was copied.

**AI assistance:** *(state honestly how AI tools were used, e.g. "Claude was used to help draft the initial code structure and documentation; all members reviewed, tested and can explain the code.")*
