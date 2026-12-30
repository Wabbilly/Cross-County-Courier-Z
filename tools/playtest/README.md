# Playtest tools

They play the real run (`probe_run.gd` extends `scripts/run.gd` and only takes notes) and never touch a save if `XDG_DATA_HOME` points at an empty folder. None of this is packed into the phone build.

All of them, the trip test too: `--drive=<id>` plays in another car (the ids are in `scripts/cars/cars.gd`), and `--set=car.share.health:0.8;car.size.wide:0.9` in `balance.tscn` tries other numbers of that car without touching its file.

- `balance.tscn`: many bot runs, one JSON line each: what hurt the car, what each zombie did, what happened to the load. `--car=stock|mid|max --play=all|idle|noshoot|noswerve|nobrake|gunner --runs=14 --to=ABQ`. With `--career=20` it plays that many runs in a row from a new game, buying parts as it goes. `--car=0.62` is any share of the parts,
  `--second=1` a car bought late in the game (8,000 miles behind him, the crew's gear comes along; with `--drive=<id> --parts=6` it has six upgrades of its own, and `CFG.shop.bare` is the number it takes),
  `--parts=19` the first 19 a career would buy (always the cheapest next one), `--tier=3` the danger, `--hp=0.6 --ammo=288` a start as a broke player. In careers `--style=home|out|fill` is
  how jobs are picked, `--gates=open` a player who has beaten every boss, `--boost=1` one who watches the ad after every run, `--save=1` one who saves the load after every wreck (note N43). `--set=threat.hurt:1,2;big_rate:0.1` tries other numbers without
  touching the game. `--same=1` makes a seed play out the same to the last digit (the dice for looks move the gun a hair otherwise), so two builds can be compared run by run. `--push=1` holds the wheel all the way forward for the whole run. One row of 14 runs is good to about 3 points of health, a career is mostly luck: play several seeds.
  Every RUN line has `road`: the quiet stretches, what the road director brought and when, its breathers. `--set=director.on:0` is a run without it; the numbers are in
  claude/godot-build-status.md. `film.tscn` has `quiet_on` and `quiet_off` (the same lull with and without it) and `look_wreck`.
- `film.tscn`: films one situation at 10 pictures a second (`--scene=`, `--out=`; `--list` prints the scenes) and prints draw calls and triangles. Needs a display, so on a server run it under `xvfb-run`. `--body=buggy`, `van`, `boat` or `technical` picks the raider truck's body; without it a film takes any of them, a recording always the original.
  `--same=1` as in `balance.tscn`, so that two builds can be compared picture by picture.
  With `--record=file.json` it writes down how the raiders move instead of taking pictures; `record_clips.py <godot> <raider_clips.json>`
  does that for every move and cuts the clips the Dev Tool's Enemies tab plays. Run it again and publish the file there after any change to
  how raiders move.
- `proofs.tscn`: small staged situations that show whether a suspected rule problem is real.
- `gun_hand.tscn`: for a new car: where the driver can hold his own handgun so that he sees it from his seat and neither it nor his arm goes through the car while he shoots. `--drive=<id>`, no screen needed. It prints lines ready for
  `cabin` in the car's file; `--only=car_pistol --drive=<id>` in the trip test then looks at the one you take.
- `same_car.sh <godot> <an older checkout>`: does the car still look the same? 350 fixed moments (every garage page, every part tried on, every camera, both gunner's views, every trailer and load; stock, half and finished, whole
  and badly damaged) on both builds, compared as pictures and as numbers. `--numbers` is a minute and needs no screen: run it after any change to the code of the car. `same_car.tscn` alone, with `--drive=<id>`, takes the same pictures of another car.

Found with these on Dec 15, 2026: claude/gameplay-audit.md in the project.

`zombies.tscn` takes close-up pictures of the game's zombies (levels of detail, every move, a row of looks). `film.tscn`'s `crowd` and
`crowd_gun` scenes show the most zombies a run can have and print what they cost.

Curves and hills: `film.tscn`'s `bend_right`, `bend_left`, `crest`, `dip`, `exit` and `bend_gunner` start just before the strongest one on
the trip. `--bend` starts any other scene inside the tightest bend, `--flat` straightens the road, `--road=A:B` and `--at=miles` pick the spot.

What lies in the road (note N56): `hazards.tscn` takes a picture of every kind of wreck and of the small stuff (`--kinds=pile,heli --dice=3 --fuel --road=FLG:ABQ --at=180`). `film.tscn`'s `hazard` films one:
`--what=semi_side --row=1 --do=pass|hit|scrape|shoot|gun --fuel --die=3`. In `balance.tscn` every RUN line has `lay` (what lay there and what became of it), and `--set=hazards.on:0` is a run without any.
A run started by hand takes `-- --hazard=pile:barrel`. The trip test: `--only=hazards`.

Rockets, what blows up, and the packs of zombies (note N57): `rockets.tscn` films one shot (`--film=pack|wreck|block|fuel|mine|hauler|front|pass --lch=1..4 --head=0..3 --view=0..4|gun|seat`,
`--still=20,40` keeps only those frames, `--low=3` as a phone on that picture level gets it). Without a screen `--table` counts how many of a pack each launcher takes and `--cost` times the
scripts with 0 to 90 zombies on the road; `--draws` prints draw calls and triangles. In `balance.tscn`, `--kit=2:1:3` is the launcher, warhead and rack on the car, `--rockets=never` a player
who does not use them, and every RUN line has `rockets` and `packs`. A run started by hand takes `-- --fit=rocket:2 --horde` (or `--horde=60`) and `--rocket`. The trip test: `--only=rockets`.

Arrivals and departures: `depart`, `exit_stop` (a stop you must make), `exit_take` (low on gas, off at Albuquerque), `exit_pass`,
`exit_low` (low on gas and driving on) and `exit_gunner`. `--tow` adds a trailer to any scene. Careers take `--style=home` (only jobs in the
home region) and `--style=out` (the long haul and what is dropped on its way).

Scenery: `looks.tscn` takes pictures of every look and sub-look from the same spots and cameras, with the draw calls and triangles of each
(`--out= --only=mojave,plains --views=chase,bumper,gunner --spots=A:B@mile --steps= --stride=`). `--plan` prints where the rivers, ramps and big things of a road are,
`--air=rain:1` forces weather. With `--headless -- --marks` it starts every road both ways and lists landmarks that found no room: run it after changing `data/world.json`.

The far country: `far.tscn -- --measure` (headless) drives every road in steps and prints, per model, how many big pieces show air under them, and how often the painted
horizon hangs over a gap (`--roads=FLG:GAL --every=250`). `--film=FLG:GAL@120 --views=chase,close,high,bumper,driver,gunner,seat --frames=1` takes pictures of one place from every
camera; add `--creep` to see whether anything far off jumps between two pictures, `--near=0.4` to try another near plane, `--fit=front:4` for parts on the car. `--clock` times
the scenery alone. Run `--measure` after a new tall model or a change to the hills. The trip test checks a few roads the same way (`--only=far`).

**As a phone shows it: `phone_view.sh <godot>`. Every chat that changes what a run or the garage looks like runs this before it pushes.** It takes 17 pictures (country, cameras, a full
road, garage, map, title) twice: with what an iPhone's graphics chip cannot do switched off and with every setting Godot has another value for on a phone
(`phone_settings.gd` writes them down from the project: coarser shadows and reflections, a simpler light), and as a computer draws them. It puts them side by side in `/tmp/phone_view/sheet.jpg` and
fails on any error, any "not supported by hardware", any missing ground, any picture that is not the computer's, and a road that runs in jerks. `--only=rockies,garage` takes some of them, `--ride`
plays the test app's whole ride that way too. Look at the sheet yourself as well. A new thing that only shows in one place needs a line in `SPOTS` (`phone_view.gd`).
Why: from Dec 18 to 26 no iPhone drew the ground beside the road, and nothing on a computer could show it (note N50). The trip test refuses the picture formats that caused it (`--only=ground`).
And until Dec 26 a phone drew the car's shadow with teeth like a saw, because Godot gives phones half the shadow picture and no soft edges: `--only=ground` compares those settings too.

**Looking for faults nobody thought of (B14).** `hunt.tscn` plays careers like `newplayer.tscn` (the same switches) and looks at everything in every picture: numbers that cannot be, a car that goes backwards,
two loads in one spot, boards without a job, runs that stay in memory, errors. `--who=rough --career=30 --home=SEA --parts=24 --gates=open`, `--bad=broke|wreck|dry` spoils every third start. `monkey.tscn` presses whatever
there is, at random, on the real game: every button of every page, fingers anywhere, the app sent away and fetched back, with a driver in between (`--from=new|old|broke|wreck|rich|mid|late --steps=600 --seed=1`, `--say=1` prints
every step). It also looks for pages without a way out, words that are none and a save that comes back different. Both print a line `FOUND` with where it was, and run without a screen. `tour.tscn` needs one: a stop with
trouble in every region of the country and a picture from every camera, to be looked at by eye (`--out= --stops=2 --only=texas --seed=1`).

**New to the graphics chip: `first_run/first_run.sh <godot>`.** What does a first run show that was never drawn before? That is what makes a phone stop: 20 to 130 ms for a shader it has not met.
It opens the game under the phone's limits as a player does, goes through the title, the garage and the map, and plays a run: `--play=once` (every button, hit, effect and raider once, the default),
`drive` (from the on-ramp to the depot; with `--beaten` he comes home with everything broken, and the page after the run and the garage are counted too), `new` (a new player's guided run), `--trip=HOU:MSY`, `--menus=0.4` for a player who taps through.
Without a run: `shop` (he looks at every other car for the first time, then buys them, and they roll in) and `garage` (he presses everything the garage has, `--steps=200`, with `--wreck` in a broken car, with `--drive=pickup` in another one). `first_draws.c` sits between Godot and the driver and
writes down everything a draw call uses for the first time. The table says what came where, `--list` names it, and with `--most=0` it fails if anything came after the road was on the screen.
What is missing belongs in `scripts/draw_ahead.gd` or `others()` in `scripts/run_warm.gd`. `--cfg=warm.draw.on:false` shows how it was until Dec 28 (38 shaders on the road).
A thing in the garage that moves in or out of the lamps' reach needs another shader on the way, because one lamp more or less on a surface is another shader. `extra_cull_margin` (scripts/car_arrival.gd) lets it count as near them all the time; how bright it is stays the same.
The trip test looks for the same without a screen (`--only=smooth_ahead`), so this is for finding out what exactly, and for what is drawn flat (the dash, the menus).
Needs gcc and xvfb-run; ten minutes for "once", because a computer without a graphics chip takes a quarter of a second for one shader.

Exits: `exits.tscn` takes pictures of one exit from set distances and cameras with the draw calls and triangles there (`--exits=FLG:ABQ@Winslow`, a depot's
code, or `heartland@turn` for the last exit before a boss; `--at=290,60,0 --views=chase,bumper,driver --air=rain:1`). `--kinds=all` shows every blockade there in turn.
With `--headless -- --list` it prints what stands at every closed exit of the country.

The car's parts: `parts.tscn` takes one picture per state of the car and camera from one start (`--sets=win,roof,engine,front,glass,hood,extras,nose,gear --views=driver,chase,bumper`,
or your own states: `--only=win:3+glass.ws:2,engine:3`), with draw calls and triangles. `--behind=bike:25:5,rammer:40` puts raiders on the road behind, held at that distance, for the
driver's mirror, and prints what the mirror itself costs. `--behind=technical:-3.5 --aside=4.7` holds one beside the car instead, so the gunner swings the gun out. `--late` is the lowest sun. For detail run it at `--resolution 1170x2532` on a screen that big.

Menus: `menus.tscn` takes a picture of every screen between two runs in the same made-up situations every time and counts the words on each
(`--out= --only=service,arrive --list`, command at the top of `menus.gd`). Run it before and after a change. The ones with "ad" in the name
need `--store=mock`. 90 to 104 are the shop: the tile, the page Cars, buying, a new car's first parts, a load that won't fit, loads that wait, the warning for a bare car (`--film` films a new car rolling in).

Buying and changing cars: `scripts/stand_ins.gd` lends the pickup and the convertible as long as their own files are not ready (the first car's model with their price, shares and cargo spots). `-- --stand-ins --drive=pickup`
puts any tool here in one. `godot --path . -- --try-shop` starts the game itself with a save of its own beside yours: 44 upgrades, $60,000, three loads on board. Checks: `--only=shop`, or one of its parts, `--only=shop_wait`.

The convertible's gunner: `tools/car_pipeline/convertible/ride.tscn` films him in a real run from beside the car while things happen (`--do=left`, `reload`, `turn`, `board` and more, command at the top of `ride.gd`), and any other car too
(`--drive=<id>`). `--eyes` takes the game's own picture instead, `--gun --track --fire` aims at whoever is there and shoots. `--only=convertible_light` weighs the car with the heaviest of everything on it.

The gunner's seat: `gunner_views.tscn` takes the same frozen moment from both of his views (over the shoulder, in the seat) at four angles of the gun, with any parts, damage,
extras or livery (`--fit= --glass= --dents= --extras= --livery= --dry --fire --up=`), and prints the draw calls. `--probe` lists the parts a view never shows (for `far_side` and `gun_hides` in the car's file, `scripts/cars`:
run it again after moving a camera in its `gunner.views`), `--arms` measures whether any of his arms is in the door, the rail, the pillar or his head at every aim, `--pick=x,y` names the part at a spot of the picture. In `film.tscn`, `--gun --track` plays the gunner (swings on to
the nearest target and shoots), `--guncam=1` films from the second view and `--guncam=2` changes view all the time.

A new player: `newcomer.tscn` plays a brand new save from the title screen until two loads are delivered, prints every first-time hint in the order it
shows and takes a picture of each (`--out= --seed= --loads=`, command at the top of the file). `--old=5000` does the same with a save from before the hints: no
beginner hint may show. Nothing is drawn between the pictures, so it takes a few minutes.

Every hint as a picture: `hint_cards.tscn` (command at the top of the file). The Dev Tool's Builds tab shows them.

Boss fights: `balance.tscn -- --boss=heartland --own=gun:2,plate:1` fits exactly those parts, `--ready=1` buys what the boss's checklist says until his card
reads "ready". The line in `CFG.boss.odds` was set with these: when a part, a gun or the boss changes, play them again.

The HUD: `hud.tscn` takes a picture of a run with everything on the glass in the same made-up moments every time (`--only=busy,hint,grab,roadblock,offer,race,exit,boss,pause --views=0,4,gun,seat --notch=55,30 --list`),
with the draw calls. `hint` is the fullest: three messages, a hint, a raider bar and three badges. Run it before and after a change to the HUD, the hints or the messages.

How the paint shines (note N54): `gloss.tscn` takes the same car from the same spots in every finish (`--looks=matte,gloss,high --shots=site,rear,paint,chase,driver,gunner,side,front,fight --paint=0,4 --state=new,bad
--place=desert,snow,rain,city,swamp --out=`), and with `--cost=5` it takes no pictures but draws one frozen moment over and over and says what a frame costs in each finish, how much of the screen is paint, and what the
scripts cost. `menus.tscn` takes `--finish=matte`. The numbers are `CFG.finishes`. The trip test: `--only=finish`.

The music: `music.tscn` records the sound of the title, the garage, a run that turns into a fight and back, the radio's stations, the pause menu, the depot and a boss, as a film without
pictures (`--only=screens,fight,radio,boss --mute --notes=`, command at the top of the file). It prints every change with its second and where each piece was, so the bar lines can be
checked: `--mute` leaves out everything but the music. In `hud.tscn` the scene `radio` shows the button and the song's name.

The garage: `garage_damage.tscn` takes a picture of the car in the depot garage per state of its damage (new, hurt, bad, wreck, partial, full, or your own like `dmg.hood:2+health:0.3`), camera
(`--views=service,jobs,trailer,engine/engine,armor/front`) and set of parts (`--fit=front:4+engine:3`), with draw calls and triangles. `--film=repair` takes every frame of a full repair. The scrapes and the
dirt it shows are drawn by `python3 tools/car_wear/make_wear.py assets/garage`. The views `trunk` and `seat` (also `trunk/load`, `seat/item`, `seat/helpless`, `seat/armed`) look into what stands
open, `--towing=Box` hitches a trailer, `--film=open` films the swing.

Over the road: `overhead.tscn` drives under every kind of sign that hangs over the road with every outside camera and trailer, takes the pictures and says how much of the picture one flat colour fills
(`--cams=0,1,2 --tow=,Flatbed,Box,Tanker --signs=guide,welcome,advance,exit,mileage --road=FLG:ABQ`). A sign the camera goes through fills a third to two thirds of it.

Trailers: `trailers.tscn` takes a picture of every trailer with every load in one frozen moment of a run, from the game's cameras and from close by (`--loads=Lumber,Diesel --views=chase,close,high,shoulder,seat,back,right,nose,top
--cond=40 --hang`), with the draw calls and triangles. `--holes` paints whatever is seen from behind bright pink and counts it: it has to be nothing.

New players and money: `newplayer.tscn` (headless) plays the first runs of many new saves with a driver of a chosen skill (`--who=bot|soso|rough`) who picks loads his way (`--pick=best|auto|fill|yellow|near`), spends his way (`--spend=keep|tag`)
and writes down every dollar, one FIRSTRUNS line per run (`--careers=14 --career=20 --seed=1`, `--ads=all` watches every ad there is, `--parts=24 --gates=open` starts further on, `--until=58` stops with the run that paid for
that many upgrades, `--same=1` rolls the same dice for two price lists). `yellow.tscn` presses only the yellow button on a new save
and takes a picture of every menu on the way (needs a display, the command is the one of `newcomer.tscn`). What was found with them: claude/new-player-report.md in the project.

The guided start: `guided.tscn` plays brand new saves through it (note N51), doing what each step says after a moment, and prints one GUIDED line per save: how long it took, the steps on the road in their
order, the cash after the run and after Service, what was on offer, what was bought and what is left (`--who=soso --careers=14 --seed=1 --look=3 --part=gun|engine`). With a display and `--out=` it takes a
picture of every step (`--notch=55,30` for an iPhone's cutout, `--resolution 768x1024` for an iPad's shape). Checks: `tools/trip_test.sh <godot> --only=guide`, or one of its parts, `--only=guide_road`.
