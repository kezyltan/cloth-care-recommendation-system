/*  knowledge_base.pl
    Cloth Care Recommendation System - FACTS

    This file holds only facts (the knowledge base). All reasoning lives
    in rules.pl. A garment is described elsewhere as:

        garment(Fabrics, Color, Soil, Stains, Features)

        Fabrics  : list of Fabric-Percent pairs, e.g. [cotton-60, polyester-40]
        Color    : white | light | bright | dark
        Soil     : light | normal | heavy
        Stains   : list of stain names, e.g. [coffee, grass]
        Features : list from [knit, lined, embellished, waterproof]
*/

:- discontiguous fabric/3, care_level/2, max_wash_temp/2, dryer/2,
                 air_dry/2, iron/2, bleach_ok/2.

/* ------------------------------------------------------------------
   1. FABRICS
   fabric(Name, Family, Description)
   Family: plant | protein | synthetic | cellulose | animal_skin
   ------------------------------------------------------------------ */
fabric(cotton,    plant,       'Natural plant fibre; strong when wet and tolerates heat').
fabric(linen,     plant,       'Flax fibre; strong but creases easily and can shrink').
fabric(wool,      protein,     'Animal hair fibre; felts and shrinks with heat and agitation').
fabric(cashmere,  protein,     'Fine goat hair; very delicate, shrinks and pills easily').
fabric(silk,      protein,     'Insect protein fibre; weak when wet, sensitive to heat and chemicals').
fabric(polyester, synthetic,   'Synthetic; durable, low shrinkage, melts under high heat').
fabric(nylon,     synthetic,   'Synthetic; strong and elastic, melts under high heat').
fabric(acrylic,   synthetic,   'Synthetic wool substitute; stretches and pills with heat').
fabric(spandex,   synthetic,   'Elastane; elasticity is destroyed by heat and chlorine').
fabric(rayon,     cellulose,   'Regenerated cellulose (viscose); weak and shrinks when wet').
fabric(acetate,   cellulose,   'Semi-synthetic; dissolved by alcohol/acetone, heat sensitive').
fabric(leather,   animal_skin, 'Animal hide; water and detergents stain and stiffen it').
fabric(pina,      plant,       'Pina (pineapple-leaf) fibre; very fine and fragile, used for barong/Filipiniana').
fabric(jusi,      plant,       'Jusi (banana/abaca or silk blend) sheer fabric; tears and wrinkles easily').
fabric(denim,     plant,       'Heavy twill cotton (maong); strong but the dye bleeds and fades').

/* ------------------------------------------------------------------
   2. CARE LIMITS PER FABRIC
   ------------------------------------------------------------------ */

% care_level(Fabric, Level)   normal | gentle | hand | professional
care_level(cotton,    normal).
care_level(linen,     normal).
care_level(polyester, normal).
care_level(nylon,     normal).
care_level(spandex,   normal).
care_level(acrylic,   gentle).
care_level(rayon,     gentle).
care_level(acetate,   hand).
care_level(wool,      hand).
care_level(cashmere,  hand).
care_level(silk,      hand).
care_level(leather,   professional).

% max_wash_temp(Fabric, DegreesCelsius)   0 = must not be washed in water
max_wash_temp(cotton,    60).
max_wash_temp(linen,     40).
max_wash_temp(polyester, 40).
max_wash_temp(nylon,     40).
max_wash_temp(spandex,   30).
max_wash_temp(acrylic,   30).
max_wash_temp(rayon,     30).
max_wash_temp(acetate,   30).
max_wash_temp(wool,      30).
max_wash_temp(cashmere,  30).
max_wash_temp(silk,      30).
max_wash_temp(leather,    0).

% dryer(Fabric, Setting)   normal | low | none (do not tumble dry)
dryer(cotton,    normal).
dryer(linen,     low).
dryer(polyester, low).
dryer(nylon,     low).
dryer(spandex,   low).
dryer(acrylic,   none).
dryer(rayon,     none).
dryer(acetate,   none).
dryer(wool,      none).
dryer(cashmere,  none).
dryer(silk,      none).
dryer(leather,   none).

% air_dry(Fabric, Method)   line | flat | shade
air_dry(cotton,    line).
air_dry(linen,     line).
air_dry(polyester, line).
air_dry(nylon,     line).
air_dry(spandex,   shade).
air_dry(acrylic,   flat).
air_dry(rayon,     shade).
air_dry(acetate,   shade).
air_dry(wool,      flat).
air_dry(cashmere,  flat).
air_dry(silk,      shade).
air_dry(leather,   shade).

% iron(Fabric, Setting)   high | medium | low | none
iron(cotton,    high).
iron(linen,     high).
iron(wool,      medium).
iron(rayon,     medium).
iron(cashmere,  low).
iron(silk,      low).
iron(polyester, low).
iron(nylon,     low).
iron(acrylic,   low).
iron(spandex,   low).
iron(acetate,   low).
iron(leather,   none).

% bleach_ok(Fabric, BleachType)   chlorine | oxygen
% A fabric with no bleach_ok/2 fact must not be bleached at all.
bleach_ok(cotton,    chlorine).
bleach_ok(cotton,    oxygen).
bleach_ok(linen,     chlorine).
bleach_ok(linen,     oxygen).
bleach_ok(polyester, oxygen).
bleach_ok(nylon,     oxygen).
bleach_ok(acrylic,   oxygen).
bleach_ok(spandex,   oxygen).
bleach_ok(rayon,     oxygen).
bleach_ok(acetate,   oxygen).

% Limits for the Filipino / special fabrics (pina, jusi, denim)
care_level(pina,  hand).     max_wash_temp(pina,  30).  dryer(pina,  none).
care_level(jusi,  hand).     max_wash_temp(jusi,  30).  dryer(jusi,  none).
care_level(denim, normal).   max_wash_temp(denim, 40).  dryer(denim, low).
air_dry(pina,  flat).        iron(pina,  low).
air_dry(jusi,  shade).       iron(jusi,  low).
air_dry(denim, line).        iron(denim, high).
bleach_ok(denim, oxygen).
% pina and jusi have no bleach_ok/2 fact -> never bleach them

/* ------------------------------------------------------------------
   3. RANKINGS - a LOWER rank is MORE restrictive.
   Used to find the most restrictive fibre in a blend.
   ------------------------------------------------------------------ */
rank(care,  professional, 1).
rank(care,  hand,         2).
rank(care,  gentle,       3).
rank(care,  normal,       4).

rank(dryer, none,   1).
rank(dryer, low,    2).
rank(dryer, normal, 3).

rank(iron,  none,   1).
rank(iron,  low,    2).
rank(iron,  medium, 3).
rank(iron,  high,   4).
% temperatures need no table: a lower temperature is simply more restrictive

/* ------------------------------------------------------------------
   4. COLOUR, SOIL AND GARMENT FEATURES
   ------------------------------------------------------------------ */
% color(Color, LoadGroup, MaxTempForColour, Description)
color(white,  whites,  60, 'White or off-white').
color(light,  lights,  40, 'Pastels and light colours').
color(bright, colours, 30, 'Bright/saturated colours that may bleed').
color(dark,   darks,   30, 'Black, navy and other dark colours').

% soil(Level, PreferredTemp, Description)
soil(light,  30, 'Worn once, no visible dirt').
soil(normal, 40, 'Everyday wear').
soil(heavy,  60, 'Visibly dirty, sweaty or muddy').

% feature(Feature, Description)
feature(knit,        'Knitted garment (sweater, cardigan) - can stretch out of shape').
feature(lined,       'Has an inner lining or structured shape (blazer, suit, coat)').
feature(embellished, 'Has sequins, beads, prints or glued decorations').
feature(waterproof,  'Has a waterproof or water-repellent coating/membrane').
feature(underwire,      'Has underwire or moulded cups (bra) - wire bends and can damage the machine').
feature(delicate_weave, 'Sheer, lace or hand-embroidered fabric - snags and tears easily').
feature(swimwear,       'Swimwear - elastic is weakened by chlorine, salt and machine agitation').
feature(bulky,          'Large or heavy item (blanket, comforter) - needs a big drum and long drying').


/* ------------------------------------------------------------------
   5. STAINS AND TREATMENTS
   ------------------------------------------------------------------ */
% stain(Stain, StainType)
stain(blood,     protein).
stain(egg,       protein).
stain(milk,      protein).
stain(sweat,     protein).
stain(coffee,    tannin).
stain(tea,       tannin).
stain(wine,      tannin).
stain(juice,     tannin).
stain(grass,     tannin).
stain(grease,    oil).
stain(makeup,    oil).
stain(lipstick,  oil).
stain(ink,       dye).
stain(mud,       particulate).

% stain_type_note(StainType, Note)
stain_type_note(protein,     'Protein stains set with heat - always treat with COLD water first').
stain_type_note(tannin,      'Tannin stains come from plants - blot, never rub, and avoid soap first').
stain_type_note(oil,         'Oil stains need absorption and a grease-cutting surfactant').
stain_type_note(dye,         'Dye stains need a solvent to lift the colour').
stain_type_note(particulate, 'Solid soil should be removed dry before wetting').

% treatment_step(StainType, Order, Agent, Instruction)
% Steps are tried in Order; an agent is skipped when agent_unsafe/3 says so.
treatment_step(protein, 1, cold_water,        'Rinse from the back of the fabric with cold running water').
treatment_step(protein, 2, enzyme_detergent,  'Soak 30 minutes in an enzyme (biological) detergent solution').
treatment_step(protein, 3, hydrogen_peroxide, 'Dab any remaining mark with 3% hydrogen peroxide, then rinse').
treatment_step(protein, 4, dish_soap,         'Gently work in a drop of mild dish soap, rinse with cold water').

treatment_step(tannin,  1, cold_water,        'Blot (do not rub) and flush from the back with cold water').
treatment_step(tannin,  2, white_vinegar,     'Dab with 1 part white vinegar to 2 parts water, then rinse').
treatment_step(tannin,  3, oxygen_bleach,     'Soak 1 hour in an oxygen-bleach solution').

treatment_step(oil,     1, baking_soda,       'Cover with baking soda for 15 minutes to absorb oil, brush off').
treatment_step(oil,     2, dish_soap,         'Work in a drop of dish soap and rinse with lukewarm water').

treatment_step(dye,     1, rubbing_alcohol,   'Dab with rubbing alcohol on a cotton ball, blotting from the outside in').
treatment_step(dye,     2, dish_soap,         'Work in a drop of dish soap and rinse').

treatment_step(particulate, 1, dry_brush,     'Let the mud dry completely, then brush off loose soil').
treatment_step(particulate, 2, liquid_detergent, 'Rub liquid detergent into the mark and leave 10 minutes').

% agent(Agent, Description)
agent(cold_water,        'cold water').
agent(enzyme_detergent,  'enzyme (biological) detergent').
agent(hydrogen_peroxide, 'hydrogen peroxide').
agent(dish_soap,         'dish soap').
agent(white_vinegar,     'white vinegar').
agent(oxygen_bleach,     'oxygen bleach').
agent(baking_soda,       'baking soda').
agent(rubbing_alcohol,   'rubbing alcohol').
agent(dry_brush,         'dry brushing').
agent(liquid_detergent,  'liquid detergent').

/* ------------------------------------------------------------------
   6. CLOTHING TYPES (klase sa sinina)
   clothing(Type, Label, TypicalFabrics, ImpliedFeatures)
   TypicalFabrics are used when the user does not know the fabric.
   ImpliedFeatures are ALWAYS added for that type of clothing.
   ------------------------------------------------------------------ */
clothing(tshirt,      'T-shirt',                     [cotton-100],               []).
clothing(polo_shirt,  'Polo shirt',                  [cotton-60, polyester-40],  []).
clothing(uniform,     'School/office uniform',       [polyester-65, cotton-35],  []).
clothing(pe_uniform,  'PE uniform / jersey',         [polyester-100],            []).
clothing(maong,       'Maong / jeans',               [denim-98, spandex-2],      []).
clothing(shorts,      'Shorts',                      [cotton-100],               []).
clothing(blouse,      'Blouse',                      [rayon-100],                []).
clothing(dress,       'Dress',                       [polyester-100],            []).
clothing(gown,        'Gown / party dress',          [polyester-100],            [embellished]).
clothing(barong,      'Barong Tagalog',              [pina-100],                 [delicate_weave]).
clothing(filipiniana, 'Filipiniana / baro''t saya',  [jusi-100],                 [delicate_weave]).
clothing(sweater,     'Sweater / cardigan',          [acrylic-100],              [knit]).
clothing(jacket,      'Jacket / hoodie',             [cotton-80, polyester-20],  []).
clothing(rain_jacket, 'Rain jacket / windbreaker',   [nylon-100],                [waterproof]).
clothing(blazer,      'Blazer / suit coat',          [wool-100],                 [lined]).
clothing(bra,         'Bra',                         [nylon-80, spandex-20],     [underwire]).
clothing(underwear,   'Underwear / panty / brief',   [cotton-95, spandex-5],     []).
clothing(socks,       'Socks',                       [cotton-80, nylon-20],      []).
clothing(swimsuit,    'Swimsuit',                    [nylon-80, spandex-20],     [swimwear]).
clothing(baby_clothes,'Baby clothes',                [cotton-100],               []).
clothing(towel,       'Towel',                       [cotton-100],               []).
clothing(bedsheet,    'Bedsheet / pillowcase',       [cotton-100],               []).
clothing(blanket,     'Blanket / comforter',         [polyester-100],            [bulky]).
clothing(leather_jacket, 'Leather jacket / bag',     [leather-100],              []).

% clothing_tip(Type, Tip) - advice specific to a type of clothing
clothing_tip(maong,        'Wash maong inside out and alone for the first 2-3 washes - indigo dye bleeds').
clothing_tip(maong,        'Jeans do not need washing after every wear; air them out between washes').
clothing_tip(bra,          'Hook the clasps first; never wring - reshape the cups and dry flat').
clothing_tip(underwear,    'Wash underwear separately from outer clothes for hygiene').
clothing_tip(socks,        'Turn socks inside out so lint and dead skin wash away').
clothing_tip(swimsuit,     'Rinse in cold tap water right after swimming to remove chlorine/salt').
clothing_tip(baby_clothes, 'Use a fragrance-free, mild detergent and rinse twice - baby skin is sensitive').
clothing_tip(towel,        'Do not use fabric softener on towels - it makes them less absorbent').
clothing_tip(bedsheet,     'Wash bedsheets weekly; hot water (if allowed) removes dust mites').
clothing_tip(blanket,      'Use a large-capacity machine or laundry shop; make sure it is fully dry to avoid amag (mildew)').
clothing_tip(barong,       'Store barong flat or on a padded hanger inside a breathable cloth bag').
clothing_tip(filipiniana,  'Iron jusi on low heat with a cloth between the iron and the fabric').
clothing_tip(uniform,      'Wash white uniform tops separately so they stay white').
clothing_tip(pe_uniform,   'Wash jerseys inside out in cold water to protect printed numbers').
clothing_tip(gown,         'Spot-clean small marks instead of washing the whole gown').
clothing_tip(sweater,      'Fold sweaters - hanging stretches the shoulders').

/* ------------------------------------------------------------------
   7. CLOTH QUALITY / CONDITION (kalidad sa tela)
   quality(Quality, Label, Description)
   A garment's quality is written inside its Features list, e.g.
       garment([cotton-100], dark, normal, [], [new])
   `good` is the default and changes nothing.
   ------------------------------------------------------------------ */
quality(new,       'New (bag-o pa)',
        'Bought recently, 1st to 3rd wash - may still shrink and the dye may bleed').
quality(good,      'Good (maayo pa)',
        'Normal condition - no special handling').
quality(worn,      'Worn (daan na)',
        'Often washed, faded or pilled - the fibres are weaker').
quality(fragile,   'Fragile (nipis o marupok na)',
        'Very thin, old/vintage, with small holes or tears - tears easily').
quality(low_grade, 'Low-grade fabric (barato nga tela)',
        'Cheap, loosely woven fabric - the dye runs and it shrinks easily').

% quality_care(Quality, MinimumCareLevel) - raises the wash method
quality_care(worn,      gentle).
quality_care(low_grade, gentle).
quality_care(fragile,   hand).

% quality_temp(Quality, MaxTemp) - extra water-temperature limit
quality_temp(new,       30).
quality_temp(worn,      40).
quality_temp(low_grade, 30).
quality_temp(fragile,   30).

% quality_dryer(Quality, MaxDryerSetting)
quality_dryer(new,       low).
quality_dryer(worn,      low).
quality_dryer(low_grade, low).
quality_dryer(fragile,   none).

% quality_iron(Quality, MaxIronSetting)
quality_iron(low_grade, medium).
quality_iron(fragile,   low).

% quality_why(Quality, Explanation) - used in the "because" text
quality_why(new,       'new fabric can still shrink and bleed dye').
quality_why(worn,      'worn fibres are weaker and pill/fade further with rough washing').
quality_why(low_grade, 'loosely woven cheap fabric shrinks and loses dye easily').
quality_why(fragile,   'thin or damaged fabric tears in a washing machine').

% bleeds_dye(Quality) - these items should be washed alone when coloured
bleeds_dye(new).
bleeds_dye(low_grade).
