/*  server.pl
    Cloth Care Recommendation System - WEB SERVER (SWI-Prolog HTTP + JSON)

    Run:   swipl src/prolog/server.pl          (then open http://localhost:8080)
    Or load it interactively and call  ?- start_server(8080).

    The web page only collects input and displays results.
    Every recommendation is computed by care_plan/2 and sort_loads/3 in rules.pl.

    API
      GET  /api/options     fabrics, colours, soil levels, stains, features, clothing types
      GET  /api/samples     the sample garments
      POST /api/recommend   {clothing, quality, fabrics:[{fabric,percent}], color, soil, stains, features}
      POST /api/loads       {garments:[{name, ...garment fields}]}
*/

:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_json)).
:- use_module(library(http/http_files)).

:- ensure_loaded(rules).

:- dynamic frontend_dir/1.
:- prolog_load_context(directory, Dir),
   directory_file_path(Dir, '../frontend', F0),
   absolute_file_name(F0, F),
   retractall(frontend_dir(_)),
   assertz(frontend_dir(F)).

:- http_handler(root(api/options),   api_options,   []).
:- http_handler(root(api/samples),   api_samples,   []).
:- http_handler(root(api/recommend), api_recommend, [method(post)]).
:- http_handler(root(api/loads),     api_loads,     [method(post)]).
:- http_handler(root(.),             serve_static,  [prefix]).

:- initialization(server_main, main).

server_main :-
    (   getenv('PORT', P), atom_number(P, Port) -> true ; Port = 8080 ),
    start_server(Port),
    thread_get_message(_).          % keep the server running

start_server(Port) :-
    http_server(http_dispatch, [port(Port)]),
    format('~nCloth Care server running at http://localhost:~w~n', [Port]),
    format('Press Ctrl+C to stop.~n').

stop_server(Port) :- http_stop_server(Port, []).

serve_static(Request) :-
    frontend_dir(Dir),
    http_reply_from_files(Dir, [indexes(['index.html'])], Request).
serve_static(Request) :-
    http_404([], Request).

/* ---------------- API handlers ---------------- */

api_options(_Request) :-
    findall(_{name:F, family:Fam, description:D}, fabric(F, Fam, D), Fabrics),
    findall(_{name:C, description:D}, color(C, _, _, D), Colors),
    findall(_{name:S, description:D}, soil(S, _, D), Soils),
    findall(_{name:S, type:T}, stain(S, T), Stains),
    findall(_{name:X, description:D}, feature(X, D), Features),
    findall(_{name:Q, label:L, description:D}, quality(Q, L, D), Qualities),
    findall(_{name:T, label:L, fabrics:FJ, features:Ft, verdict:V},
            ( clothing(T, L, Fs, Ft), quick_check(T, V, _),
              findall(_{fabric:F, percent:P}, member(F-P, Fs), FJ) ),
            Clothing),
    reply_json_dict(_{fabrics:Fabrics, colors:Colors, soils:Soils,
                      stains:Stains, features:Features, clothing:Clothing,
                      qualities:Qualities}).

api_samples(_Request) :-
    findall(J, ( sample(Id, Desc, G), garment_json(G, J0),
                 put_dict(_{id:Id, description:Desc}, J0, J) ), Samples),
    reply_json_dict(Samples).

api_recommend(Request) :-
    http_read_json_dict(Request, In, [value_string_as(atom)]),
    json_garment(In, garment(Fs, C, S, St, Ft0)),
    field(In, quality, good, Q0), ( Q0 == '' -> Q = good ; Q = Q0 ),
    (   get_dict(clothing, In, Type), Type \== '', Type \== null
    ->  clothing_plan(Type, Q, Fs, C, S, St, Ft0, Plan),
        format(string(Query), 'clothing_plan(~q, ~q, ~q, ~q, ~q, ~q, ~q, Plan).',
               [Type, Q, Fs, C, S, St, Ft0])
    ;   add_quality(Q, Ft0, Ft),
        G = garment(Fs, C, S, St, Ft),
        care_plan(G, Plan),
        format(string(Query), 'care_plan(~q, Plan).', [G])
    ),
    reply_json_dict(Plan.put(query, Query)).

api_loads(Request) :-
    http_read_json_dict(Request, In, [value_string_as(atom)]),
    (   get_dict(garments, In, Items) -> true ; Items = [] ),
    findall(Name-G, ( member(I, Items),
                      ( get_dict(name, I, Name) -> true ; Name = unnamed ),
                      json_garment(I, G0), with_clothing(I, G0, G) ), Named),
    sort_loads(Named, Loads, Rejected),
    reply_json_dict(_{loads:Loads, rejected:Rejected}).

/* ---------------- JSON <-> garment term ----------------
   Missing or malformed fields become values that validate/2 rejects,
   so the user always gets a readable error instead of a crash. */

json_garment(D, garment(Fs, C, S, St, Ft)) :-
    field(D, fabrics,  [],      FL),
    ( is_list(FL) -> maplist(json_fabric, FL, Fs) ; Fs = FL ),
    field(D, color,    missing, C),
    field(D, soil,     missing, S),
    field(D, stains,   [],      St),
    field(D, features, [],      Ft).

json_fabric(D, F-P) :-
    is_dict(D), !,
    field(D, fabric,  missing, F),
    field(D, percent, 0,       P0),
    ( atom(P0), atom_number(P0, N) -> P = N ; P = P0 ).
json_fabric(X, X).

% with_clothing(+Json, +Garment0, -Garment): add a clothing type's implied features
with_clothing(D, garment(Fs, C, S, St, Ft0), G) :-
    field(D, quality, good, Q),
    add_quality(Q, Ft0, Ft1),
    (   get_dict(clothing, D, T), clothing(T, _, _, _)
    ->  clothing_garment(T, Fs, C, S, St, Ft1, G)
    ;   G = garment(Fs, C, S, St, Ft1)
    ).

% add_quality(+Quality, +Features0, -Features): good/empty adds nothing
add_quality(Q, Ft, Ft) :- ( Q == good ; Q == '' ; \+ is_list(Ft) ), !.
add_quality(Q, Ft, [Q|Ft]).

field(D, Key, Default, V) :- ( get_dict(Key, D, V0) -> V = V0 ; V = Default ).

garment_json(garment(Fs, C, S, St, Ft),
             _{fabrics:FJ, color:C, soil:S, stains:St, features:Ft}) :-
    findall(_{fabric:F, percent:P}, member(F-P, Fs), FJ).