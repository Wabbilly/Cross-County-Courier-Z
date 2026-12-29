# Exit numbers and real miles

Where the exit numbers (`num`), the mile data (`posts`) and the positions in `data/world.json` come from. Written Dec 18, 2026 by the roads-signs chat; Atlantic City and its two roads added on Dec 28, 2026.

- 510 exits, 509 with a real number, 1 without.
- Numbers and places of interchanges: the highway files of the **Travel Mapping** project (github.com/TravelMapping/HighwayData, its state of Dec 17, 2026), which list every interchange of every interstate with its current exit number and its coordinates. The repository states no licence, so only facts were taken from it (a number, a mileage), none of its files.
- Checked against the exit lists in **Wikipedia** ("Interstate N in State") for 20 stretches of highway: I-5, I-15 CA; I-20 TX; I-29 ND and SD; I-40 AZ and NC; I-64 IN; I-65 AL; I-70 OH; I-80 NE and PA; I-81 VA; I-90 MN and NY; I-94 WI; I-95 FL and NC; the Ohio and Florida turnpikes; and on Dec 28 for the New Jersey Turnpike, the Garden State Parkway and the Atlantic City Expressway. 101 of the exits below were looked up there and are marked "W". Every number compared was the same in both, with one exception: US-52 to Rochester, Minnesota is 217 in Wikipedia and 218 in Travel Mapping, so Rochester has the US-63 exit (209) instead.
- The other exits are the interchange that serves the town best by its crossing road: a business loop named for the town, else the US or state route into it, else the nearest one to the town's centre. Which of two neighbouring exits a sign names for the town was not looked up for these.
- Some states number interchanges 250A and 250B where this list has 250, or the other way round.
- `at` is the real distance from the road's first town along the highway, scaled to the road's miles in the game.

## Real miles (`posts`)

Worked out from the same files: the real distance along the highway from the state line, set to the mile-based exit numbers where a state has them. They agree with the exit numbers to within about a mile there. Approximate, measured from the state line only, in: I-5 in Oregon's last miles, I-90 in New York (its real posts are the Thruway's and count from New York City; the game counts from the Pennsylvania line so that they follow the interstate rule), I-95 in Connecticut, New Hampshire, Delaware and New Jersey (the real posts in New Jersey are the Turnpike's), I-79 near Pittsburgh, and US-93 in Arizona (its real posts start at the Nevada line, so they count down toward it). Georgia's bit of I-24 carries on Tennessee's miles, as it really does. Where two interstates share a road the posts are those of one of them (`by`).

Without mile data: the last mile or so into St. Louis, Memphis, Omaha, Yuma, Washington and New York, where the road is in a state for too short a stretch.

## Control cities (`control`)

The next big town on the same highway in each direction: a depot, a state capital or a town of 90,000 or more. Not taken from a list: the official one (AASHTO) was not found in a readable form. Real signs differ in places.

## Roads whose miles are more than 15% off the real distance

Not changed, for Billy to decide:

- Santa Fe to Raton, I-25: 135 in the game, about 167 really.

## Exits without a number

- Anthony (I-10, New Mexico and Texas line): the exit on the line carries 0 or 0A depending on the source.

## Towns replaced

- Oklahoma City to Little Rock, I-40: Fort Smith became Van Buren. I-40 passes north of Fort Smith; exit 5 is Van Buren's own.
- San Francisco to Los Angeles, I-5: Tracy became Patterson and Santa Clarita became Valencia, the names on the signs of exits 434 and 169.

Towns well off the highway were kept where its own signs name them: Bakersfield and Coalinga (I-5), Tyler (I-20), Evansville (I-64), Vermillion and Wahpeton (I-29), Rochester (I-90, both of them), State College (I-80), Durham (I-40) and others marked W below.

## Every exit

Distance is from the town's centre to the interchange, in miles. "Crossing" is the numbered road met there.


### I-4

**Tampa to Orlando** (90 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 35 | Lakeland | 32 | I-4 FL | 3.4 | US98 |  |
| 70 | Kissimmee | 64 | I-4 FL | 8.1 | US192 |  |

**Orlando to Jacksonville** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 21 | Sanford | 104 | I-4 FL | 3.7 | US17, US92 |  |
| 50 | Daytona Beach | 260C | I-95 FL | 4.6 | US92 | W |
| 105 | St. Augustine | 318 | I-95 FL | 6.0 | FL16 | W |


### I-5

**San Diego to Los Angeles** (125 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 39 | Oceanside | 53 | I-5 CA | 0.5 | CA76Bus(Oceanside) | W |
| 86 | Irvine | 97 | I-5 CA | 3.5 |  |  |

**Los Angeles to Sacramento** (410 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 125 | Bakersfield | 253 | I-5 CA | 17.9 | CA58 | W |
| 215 | Coalinga | 337 | I-5 CA | 11.8 | CA145, CA33 | W |
| 360 | Stockton | 472 | I-5 CA | 0.8 | CA4 | W |

**Sacramento to Redding** (165 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 60 | Williams | 577 | I-5 CA | 0.3 | CA20Bus(Williams) | W |
| 134 | Red Bluff | 649 | I-5 CA | 0.6 | US99His(Red Bluff), CA36 |  |

**Redding to Portland** (390 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 87 | Yreka | 773 | I-5 CA | 2.2 | I-5BL(Yreka, CA) | W |
| 137 | Medford | 30 | I-5 OR | 1.6 | OR62 |  |
| 289 | Eugene | 194 | I-5 OR | 2.0 | I-105, OR126 |  |
| 345 | Salem | 253 | I-5 OR | 3.0 | OR22, OR99E |  |

**Portland to Seattle** (165 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 45 | Kelso | 39 | I-5 WA | 0.6 | LCTrl, WA4 |  |
| 108 | Olympia | 105 | I-5 WA | 0.9 |  |  |
| 135 | Tacoma | 133 | I-5 WA | 1.5 | I-705, WA7 |  |

**San Francisco to Los Angeles** (380 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 10 | Oakland | 21B | I-580 CA | 1.3 | JBTrl |  |
| 41 | Livermore | 52 | I-580 CA | 1.3 |  |  |
| 82 | Patterson | 434 | I-5 CA | 2.8 |  | W |
| 178 | Coalinga | 337 | I-5 CA | 11.8 | CA145, CA33 | W |
| 258 | Buttonwillow | 257 | I-5 CA | 4.1 | CA58 | W |
| 309 | Lebec | 207 | I-5 CA | 0.4 |  | W |
| 346 | Valencia | 169 | I-5 CA | 3.1 |  | W |


### I-8

**San Diego to Yuma** (170 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 112 | El Centro | 115 | I-8 CA | 1.4 | I-8BL(El Centro, CA), US99His(Indio) |  |

**Yuma to Tucson** (245 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 119 | Gila Bend | 115 | I-8 AZ | 1.5 | I-8BL(Gila Bend, AZ) |  |
| 180 | Casa Grande | 174 | I-8 AZ | 3.7 |  |  |


### I-10

**Los Angeles to Phoenix** (405 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 103 | Palm Springs | 111 | I-10 CA | 10.0 | US99His(Indio), CA111 |  |
| 242 | Blythe | 240 | I-10 CA | 0.5 | I-10BL(Blythe, CA) |  |
| 265 | Quartzsite | 17 | I-10 AZ | 0.7 | I-10BL(Quartzsite, AZ), US95 |  |

**Phoenix to Tucson** (120 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 53 | Casa Grande | 194 | I-10 AZ | 4.1 | AZ287 |  |
| 97 | Marana | 236 | I-10 AZ | 1.8 |  |  |

**Tucson to Las Cruces** (280 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 46 | Benson | 303 | I-10 AZ | 1.7 | I-10BL(Benson, AZ), US80His(Douglas) |  |
| 84 | Willcox | 340 | I-10 AZ | 1.2 | US191, AZ186 |  |
| 159 | Lordsburg | 22 | I-10 NM | 0.6 | NM494 |  |
| 221 | Deming | 82A | I-10 NM | 0.1 | US180, US70 |  |

**Las Cruces to El Paso** (45 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 26 | Anthony | none | I-10 TX | 1.4 | US180, US85 |  |

**El Paso to Van Horn** (125 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 31 | Fabens | 49 | I-10 TX | 2.0 | FM793 |  |
| 91 | Sierra Blanca | 107 | I-10 TX | 0.1 | RM1111 |  |

**Van Horn to San Antonio** (450 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 125 | Fort Stockton | 259A | I-10 TX | 0.9 | US67, FM1053 |  |
| 236 | Ozona | 365 | I-10 TX | 0.3 | TX163 |  |
| 331 | Junction | 456 | I-10 TX | 1.3 | US377, US83 |  |
| 385 | Kerrville | 508 | I-10 TX | 2.4 | TX16 |  |

**San Antonio to Houston** (215 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 42 | Seguin | 609 | I-10 TX | 2.1 | TX123Bus(Seguin), TX130 |  |
| 136 | Columbus | 696 | I-10 TX | 1.0 | TX71, TX71Bus(Columbus) |  |
| 185 | Katy | 741 | I-10 TX | 1.0 | US90 |  |

**Houston to New Orleans** (360 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 90 | Beaumont | 855 | I-10 TX | 0.6 | US90 |  |
| 148 | Lake Charles | 31A | I-10 LA | 1.6 | US90, US90Bus(Lake Charles, LA) |  |
| 223 | Lafayette | 103 | I-10 LA | 2.5 | I-49, US167 |  |
| 277 | Baton Rouge | 155B | I-10 LA | 0.6 | I-110 |  |

**New Orleans to Mobile** (150 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 32 | Slidell | 265 | I-10 LA | 1.6 | US190Bus(Slidell, LA) |  |
| 77 | Gulfport | 34 | I-10 MS | 4.5 | US49 |  |
| 89 | Biloxi | 46A | I-10 MS | 3.9 |  |  |

**Mobile to Tallahassee** (255 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 56 | Pensacola | 12 | I-10 FL | 5.7 | I-110 |  |
| 103 | Crestview | 56 | I-10 FL | 2.5 | FL85 |  |
| 188 | Marianna | 136 | I-10 FL | 3.1 | FL276 |  |

**Tallahassee to Jacksonville** (180 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 92 | Live Oak | 283 | I-10 FL | 2.8 | US129 |  |
| 115 | Lake City | 303 | I-10 FL | 3.6 | US441 |  |


### I-15

**San Diego to Barstow** (170 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 24 | Escondido | 31 | I-15 CA | 0.8 |  | W |
| 50 | Temecula | 58 | I-15 CA | 1.0 | US395His(Temecula), CA79 | W |
| 114 | San Bernardino | 123 | I-15 CA | 10.6 | I-215 | W |
| 141 | Victorville | 153A | I-15 CA | 0.8 | I-15BL(Victorville, CA), US66His(Barstow) |  |

**Barstow to Las Vegas** (155 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 62 | Baker | 245 | I-15 CA | 0.9 |  | W |
| 113 | Primm | 1 | I-15 NV | 0.1 |  |  |

**Las Vegas to Cove Fort** (250 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 82 | Mesquite | 122 | I-15 NV | 0.5 | I-15BL(Mesquite, NV) |  |
| 122 | St. George | 8 | I-15 UT | 1.5 | I-15BL(St. George, UT), UT34 |  |
| 174 | Cedar City | 59 | I-15 UT | 1.0 | UT56 |  |
| 229 | Beaver | 112 | I-15 UT | 1.3 | I-15BL(Beaver, UT), UT160 |  |

**Cove Fort to Salt Lake City** (175 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 35 | Fillmore | 167 | I-15 UT | 1.6 | I-15BL(Fillmore, UT), UT99 |  |
| 93 | Nephi | 225 | I-15 UT | 1.0 | UT132 |  |
| 133 | Provo | 265 | I-15 UT | 1.4 | UT114 |  |

**Salt Lake City to Idaho Falls** (215 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 36 | Ogden | 342 | I-15 UT | 1.7 | I-84, UT53 |  |
| 75 | Tremonton | 381 | I-15 UT | 1.7 | I-15BL(Tremonton, UT), UT30 |  |
| 167 | Pocatello | 71 | I-15 ID | 1.9 | I-15BL(Pocatello, ID), CATrl |  |

**Idaho Falls to Butte** (200 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 48 | Dubois | 167 | I-15 ID | 0.5 | ID22, NPTrl |  |
| 139 | Dillon | 63 | I-15 MT | 0.6 | I-15BL(Dillon, MT), LCTrl |  |

**Los Angeles to Barstow** (115 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 35 | Ontario | 51 | I-10 CA | 1.7 | CA83 |  |
| 56 | San Bernardino | 123 | I-15 CA | 10.6 | I-215 | W |
| 84 | Victorville | 153A | I-15 CA | 0.8 | I-15BL(Victorville, CA), US66His(Barstow) |  |


### I-17

**Phoenix to Flagstaff** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 64 | Cordes Junction | 262 | I-17 AZ | 0.3 | AZ69 |  |
| 89 | Camp Verde | 287 | I-17 AZ | 2.0 | AZ260 |  |


### I-20

**Van Horn to Midland** (200 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 92 | Pecos | 37 | I-20 TX | 3.7 | I-20BL(Pecos, TX) | W |
| 173 | Odessa | 112 | I-20 TX | 4.6 | FM1936 | W |

**Midland to Abilene** (160 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 46 | Big Spring | 179 | I-20 TX | 1.9 | I-20BL(Big Spring, TX) | W |
| 114 | Sweetwater | 244 | I-20 TX | 1.5 | US84, TX70 | W |

**Abilene to Dallas** (195 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 57 | Eastland | 340 | I-20 TX | 1.9 | TX6 | W |
| 131 | Weatherford | 408 | I-20 TX | 2.1 | FM51, TX171 |  |
| 162 | Fort Worth | 15A | I-30 TX | 1.5 | I-35W, US287Bus(Fort Worth, TX) |  |

**Dallas to Shreveport** (205 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 100 | Tyler | 556 | I-20 TX | 9.5 | US69 | W |
| 142 | Longview | 595 | I-20 TX | 4.0 | US259, TX322 | W |
| 165 | Marshall | 617 | I-20 TX | 3.8 | US59 | W |

**Shreveport to Jackson** (240 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 74 | Ruston | 85 | I-20 LA | 1.2 | US167, US63 |  |
| 109 | Monroe | 117C | I-20 LA | 0.9 | US165Bus(Monroe, LA), LA15 |  |
| 194 | Vicksburg | 4 | I-20 MS | 2.1 | US61, US80 |  |

**Jackson to Birmingham** (245 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 94 | Meridian | 153 | I-20 MS (numbered as I-59) | 1.0 | I-59, US11 |  |
| 188 | Tuscaloosa | 71 | I-20 AL | 2.9 | I-359, I-59 |  |

**Birmingham to Atlanta** (160 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 65 | Anniston | 185 | I-20 AL | 3.8 | AL21 |  |
| 138 | Douglasville | 37 | I-20 GA | 1.8 | GA92 |  |

**Atlanta to Columbia** (220 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 60 | Madison | 114 | I-20 GA | 2.8 | US129, US441 |  |
| 149 | Augusta | 199 | I-20 GA | 4.8 | GA28 |  |
| 170 | Aiken | 18 | I-20 SC | 5.6 | SC19 |  |


### I-22

**Birmingham to Memphis** (240 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 37 | Jasper | 63 | I-22 AL | 1.7 | US78, AL269 |  |
| 88 | Hamilton | 11 | I-22 AL | 3.6 | US78, AL17 |  |
| 130 | Tupelo | 86 | I-22 MS | 2.6 | US45, US78 |  |
| 153 | New Albany | 63 | I-22 MS | 1.0 | US78, MS30 |  |


### I-24

**Chattanooga to Nashville** (130 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 43 | Monteagle | 134 | I-24 TN | 0.5 | US41Alt(Nashville, TN), US64 |  |
| 66 | Manchester | 111 | I-24 TN | 1.0 | TN55 |  |
| 100 | Murfreesboro | 78 | I-24 TN | 2.5 | TN96 |  |
| 112 | Smyrna | 66 | I-24 TN | 3.0 | TN266 |  |


### I-25

**Las Cruces to Albuquerque** (220 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 75 | Truth or Consequences | 79 | I-25 NM | 2.0 | I-25BL(Truth or Consequences, NM), US85 |  |
| 144 | Socorro | 147 | I-25 NM | 1.2 | I-25BL(Socorro, NM), US85 |  |

**Albuquerque to Santa Fe** (65 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 18 | Bernalillo | 240 | I-25 NM | 0.5 | US85, NM473 |  |

**Santa Fe to Raton** (135 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 49 | Las Vegas | 345 | I-25 NM | 0.9 | US85, NM104 |  |
| 103 | Springer | 412 | I-25 NM | 0.9 | I-25BL(Springer, NM), US85 |  |

**Raton to Pueblo** (105 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 21 | Trinidad | 13B | I-25 CO | 0.7 | US85, US87 |  |
| 57 | Walsenburg | 49 | I-25 CO | 1.2 | I-25BL(Walsenburg, CO), US160 |  |

**Pueblo to Denver** (120 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 47 | Colorado Springs | 142 | I-25 CO | 0.5 | US85, US87 |  |
| 90 | Castle Rock | 182 | I-25 CO | 0.6 | US85, US87 |  |

**Denver to Cheyenne** (110 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 52 | Loveland | 257 | I-25 CO | 4.4 | US34, US87 |  |
| 66 | Fort Collins | 269 | I-25 CO | 4.4 | US87, CO14 |  |

**Cheyenne to Casper** (160 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 62 | Wheatland | 78 | I-25 WY | 0.8 | I-25BL(Wheatland, WY), US87 |  |
| 117 | Douglas | 140 | I-25 WY | 1.5 | I-25BL(Douglas, WY), US20 |  |

**Casper to Buffalo** (120 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 72 | Kaycee | 254 | I-25 WY | 0.4 | US87, WY191 |  |


### I-27

**Lubbock to Amarillo** (130 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 49 | Plainview | 49 | I-27 TX | 2.5 | US70, US87 |  |
| 111 | Canyon | 106 | I-27 TX | 2.2 | TX217 |  |


### I-29

**Kansas City to Omaha** (190 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 55 | St. Joseph | 47 | I-29 MO | 2.9 | US71, MO6 |  |
| 189 | Council Bluffs | 53A | I-29 IA | 2.5 | US6, LCTrl |  |

**Omaha to Sioux Falls** (185 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 99 | Sioux City | 148 | I-29 IA | 0.9 | US20Bus(Sioux City, IA), US20His |  |
| 130 | Vermillion | 26 | I-29 SD | 7.0 | LCTrl, SD50 | W |

**Sioux Falls to Fargo** (260 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 58 | Brookings | 132 | I-29 SD | 2.0 | I-29BS(Brookings, SD), US14 | W |
| 107 | Watertown | 177 | I-29 SD | 2.9 | US212 | W |
| 214 | Wahpeton | 23 | I-29 ND | 10.9 | US81, ND13 | W |


### I-30

**Dallas to Little Rock** (335 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 52 | Greenville | 94B | I-30 TX | 1.5 | US67, US69Bus(Greenville, TX) |  |
| 123 | Mount Pleasant | 162A | I-30 TX | 1.5 | US271Bus(Mount Pleasant, TX) |  |
| 184 | Texarkana | 220A | I-30 TX | 3.5 | I-369, US59 |  |
| 219 | Hope | 30 | I-30 AR | 1.5 | US278, TTTrl |  |
| 264 | Arkadelphia | 73 | I-30 AR | 2.3 | AR51, AR8 |  |


### I-35

**Laredo to San Antonio** (165 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 72 | Cotulla | 68 | I-35 TX | 1.0 | I-35BL(Cotulla, TX) |  |
| 107 | Pearsall | 101 | I-35 TX | 1.3 | FM140 |  |

**San Antonio to Austin** (85 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 35 | New Braunfels | 187 | I-35 TX | 1.2 | FM725 |  |
| 54 | San Marcos | 205 | I-35 TX | 1.2 | TX142, TX21 |  |

**Austin to Dallas** (210 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 71 | Temple | 301 | I-35 TX | 1.0 | TX53 |  |
| 107 | Waco | 334 | I-35 TX | 1.4 | US77, TXLp2 |  |
| 144 | Hillsboro | 368A | I-35 TX | 2.0 | US77, TX171 |  |

**Dallas to Oklahoma City** (215 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 39 | Denton | 465B | I-35E TX | 1.3 | US377, US377Spr(Denton, TX) |  |
| 74 | Gainesville | 498 | I-35 TX | 1.6 | US77, US82 |  |
| 114 | Ardmore | 31 | I-35 OK | 1.4 | US70 |  |
| 197 | Norman | 109 | I-35 OK | 2.6 |  |  |

**Oklahoma City to Wichita** (175 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 35 | Guthrie | 157 | I-35 OK | 1.8 | OK33 |  |
| 67 | Perry | 186 | I-35 OK | 2.2 | US64 |  |
| 144 | Wellington | 19 | I-35 KS | 2.0 | KSTpk |  |

**Wichita to Kansas City** (205 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 26 | El Dorado | 71 | I-35 KS | 2.2 | KSTpk |  |
| 89 | Emporia | 130 | I-35 KS | 1.4 | KS99 |  |
| 150 | Ottawa | 187 | I-35 KS | 2.0 | US50, US59 |  |

**Kansas City to Des Moines** (205 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 54 | Cameron | 54 | I-35 MO | 1.5 | I-35BL(Cameron, MO), US36 |  |
| 93 | Bethany | 92 | I-35 MO | 0.8 | US136 |  |
| 151 | Osceola | 33 | I-35 IA | 1.6 | US34, MPTrl |  |

**Des Moines to Minneapolis** (270 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 30 | Ames | 111 | I-35 IA | 3.1 | I-35BL(Ames, IA), US30 |  |
| 123 | Mason City | 194 | I-35 IA | 7.8 | I-35BL(Clear Lake, IA), US18 |  |
| 165 | Albert Lea | 12 | I-35 MN | 2.7 | I-35BL(Albert Lea, MN), US65 |  |
| 198 | Owatonna | 41 | I-35 MN | 1.0 |  |  |

**Minneapolis to Duluth** (155 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 80 | Hinckley | 183 | I-35 MN | 0.6 | MN23, MN48 |  |
| 136 | Cloquet | 237 | I-35 MN | 2.2 | MN33 |  |


### I-40

**Barstow to Kingman** (195 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 48 | Ludlow | 50 | I-40 CA | 0.4 | US66His(Barstow) |  |
| 135 | Needles | 141 | I-40 CA | 0.8 | I-40BL(Needles, CA), US66His(Needles) |  |

**Kingman to Flagstaff** (155 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 75 | Seligman | 121 | I-40 AZ | 1.0 | I-40BL(Seligman, AZ) | W |
| 119 | Williams | 163 | I-40 AZ | 0.7 |  | W |

**Flagstaff to Gallup** (190 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 57 | Winslow | 253 | I-40 AZ | 1.1 | US180 | W |
| 91 | Holbrook | 286 | I-40 AZ | 0.7 | I-40BL(Holbrook, AZ), US66His(Holbrook) | W |

**Gallup to Albuquerque** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 64 | Grants | 85 | I-40 NM | 2.1 | I-40BL(Grants, NM), NM122 |  |
| 94 | Laguna | 114 | I-40 NM | 0.8 | NM124 |  |

**Albuquerque to Amarillo** (310 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 41 | Moriarty | 196 | I-40 NM | 1.3 | NM41 |  |
| 127 | Santa Rosa | 275 | I-40 NM | 0.7 | I-40BL(Santa Rosa, NM), US54 |  |
| 189 | Tucumcari | 332 | I-40 NM | 1.4 | US54, NM209 |  |
| 273 | Vega | 36 | I-40 TX | 0.4 | US385 |  |

**Amarillo to Oklahoma City** (280 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 101 | Shamrock | 163 | I-40 TX | 1.2 | US83 |  |
| 158 | Elk City | 38 | I-40 OK | 1.6 | OK34, OK6 |  |
| 188 | Clinton | 66 | I-40 OK | 1.0 | US183 |  |
| 253 | El Reno | 125 | I-40 OK | 2.4 | I-40BL(El Reno, OK), US270 |  |

**Oklahoma City to Little Rock** (340 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 37 | Shawnee | 186 | I-40 OK | 4.0 | OK18, OK3E |  |
| 92 | Henryetta | 240 | I-40 OK | 0.8 | I-40BL(Henryetta, OK), US62 |  |
| 190 | Van Buren | 5 | I-40 AR | 1.8 | AR59, BOTrl |  |
| 267 | Russellville | 81 | I-40 AR | 1.9 | AR27, AR7 |  |
| 312 | Conway | 125 | I-40 AR | 1.6 | US65, US65Bus(Conway, AR) |  |

**Little Rock to Memphis** (150 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 71 | Brinkley | 216 | I-40 AR | 1.5 | US49, US63 |  |
| 99 | Forrest City | 241 | I-40 AR | 2.0 | AR1B |  |
| 142 | West Memphis | 278 | I-40 AR | 1.4 | I-55, US61 |  |

**Memphis to Nashville** (225 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 89 | Jackson | 80 | I-40 TN | 4.1 | US412, US45Byp(Jackson, TN) |  |
| 187 | Dickson | 172 | I-40 TN | 4.9 | TN46 |  |

**Nashville to Knoxville** (185 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 31 | Lebanon | 238 | I-40 TN | 1.8 | US231 |  |
| 81 | Cookeville | 287 | I-40 TN | 1.9 | TN136 |  |
| 113 | Crossville | 317 | I-40 TN | 3.7 | US127 |  |

**Knoxville to Greensboro** (265 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 45 | Newport | 435 | I-40 TN | 1.6 | US321, TN32 |  |
| 106 | Asheville | 51 | I-40 NC | 3.6 | US25Alt(Asheville, NC) | W |
| 175 | Hickory | 125 | I-40 NC | 2.1 |  | W |
| 238 | Winston-Salem | 192 | I-40 NC | 2.6 |  | W |

**Greensboro to Raleigh** (75 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 19 | Burlington | 145 | I-40 NC (numbered as I-85) | 2.2 | I-85, NC49 |  |
| 47 | Durham | 270 | I-40 NC | 6.3 | US15, US501 | W |


### I-44

**Oklahoma City to Tulsa** (110 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 49 | Chandler | 166 | I-44 OK | 1.2 | TurTpk |  |
| 100 | Sapulpa | 215 | I-44 OK | 0.8 | TurTpk |  |

**Tulsa to Springfield** (190 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 30 | Claremore | 255 | I-44 OK | 1.6 | WilRogTpk |  |
| 67 | Vinita | 289 | I-44 OK | 1.3 | WilRogTpk |  |
| 118 | Joplin | 8 | I-44 MO | 3.2 | I-49BL(Joplin, MO) |  |
| 158 | Mount Vernon | 46 | I-44 MO | 1.1 | I-44BL(Mount Vernon, MO), MO265 |  |

**Springfield to St. Louis** (220 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 53 | Lebanon | 129 | I-44 MO | 1.1 | MO32, MO5 |  |
| 112 | Rolla | 186 | I-44 MO | 0.8 | I-44BL(Rolla, MO), US63 |  |
| 151 | Sullivan | 225 | I-44 MO | 0.7 |  |  |


### I-45

**Dallas to Houston** (240 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 34 | Ennis | 251B | I-45 TX | 0.7 | TX34 |  |
| 55 | Corsicana | 231 | I-45 TX | 1.6 | US287, TX31Bus(Corsicana) |  |
| 108 | Buffalo | 178 | I-45 TX | 1.4 | US79 |  |
| 171 | Huntsville | 116 | I-45 TX | 1.2 | US190, TX30 |  |
| 201 | Conroe | 87 | I-45 TX | 0.9 | TX105 |  |


### I-55

**New Orleans to Jackson** (185 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 56 | Hammond | 31 | I-55 LA | 2.4 | US190 |  |
| 108 | McComb | 17 | I-55 MS | 1.6 | US98 |  |
| 130 | Brookhaven | 40 | I-55 MS | 2.0 |  |  |

**Jackson to Memphis** (225 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 25 | Canton | 119 | I-55 MS | 1.9 | MS22 |  |
| 120 | Grenada | 206 | I-55 MS | 2.2 | MS333Sce(Grenada Lake), MS7 |  |
| 160 | Batesville | 243 | I-55 MS | 1.4 | US278, MS6 |  |

**Memphis to St. Louis** (275 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 67 | Blytheville | 67 | I-55 AR | 2.5 | US78, AR151 |  |
| 137 | Sikeston | 67 | I-55 MO | 3.2 | US62 |  |
| 164 | Cape Girardeau | 95 | I-55 MO | 3.2 | MO74 |  |
| 243 | Festus | 175 | I-55 MO | 0.7 | GRR |  |

**St. Louis to Chicago** (300 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 101 | Springfield | 98 | I-55 IL | 2.6 | I-72, US36 |  |
| 164 | Bloomington | 160 | I-55 IL | 1.8 | I-74, US150 |  |
| 260 | Joliet | 253 | I-55 IL | 5.5 | US52 |  |


### I-64

**St. Louis to Louisville** (275 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 81 | Mount Vernon | 95 | I-64 IL (numbered as I-57) | 2.7 | I-57, IL15 |  |
| 167 | Evansville | 25 | I-64 IN | 13.3 | US41 | W |
| 252 | Corydon | 105 | I-64 IN | 1.9 | IN135 | W |

**Louisville to Lexington** (80 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 32 | Shelbyville | 35 | I-64 KY | 2.0 | KY53 |  |
| 51 | Frankfort | 53 | I-64 KY | 3.1 | US127 |  |

**Lexington to Charleston** (180 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 60 | Morehead | 137 | I-64 KY | 2.5 | KY32 |  |
| 117 | Ashland | 191 | I-64 KY | 7.0 | US23 |  |
| 126 | Huntington | 8 | I-64 WV | 1.8 | WV152, WV527 |  |

**Charleston to Richmond** (270 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 47 | Beckley | 44 | I-64 WV (numbered as I-77) | 1.9 | I-77, WV3 |  |
| 94 | Lewisburg | 169 | I-64 WV | 1.4 | US219 |  |
| 180 | Staunton | 220 | I-64 VA (numbered as I-81) | 3.0 | I-81, VA262 |  |
| 211 | Charlottesville | 121 | I-64 VA | 1.3 | VA20 |  |


### I-65

**Mobile to Montgomery** (175 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 96 | Evergreen | 96 | I-65 AL | 1.7 | AL83 | W |
| 132 | Greenville | 130 | I-65 AL | 2.0 | AL10Trk(Greenville), AL185 | W |

**Montgomery to Birmingham** (95 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 40 | Clanton | 208 | I-65 AL | 2.0 |  | W |
| 72 | Alabaster | 238 | I-65 AL | 1.1 | US31 | W |

**Birmingham to Nashville** (210 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 52 | Cullman | 308 | I-65 AL | 1.8 | US278 | W |
| 88 | Decatur | 340 | I-65 AL | 4.9 | I-565, US72Alt(Decatur, AL) | W |
| 168 | Columbia | 46 | I-65 TN | 8.2 | US412, TN99 |  |

**Nashville to Louisville** (175 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 61 | Bowling Green | 22 | I-65 KY | 4.1 | US231 |  |
| 134 | Elizabethtown | 94 | I-65 KY | 2.1 | US62, US62Trk(Elizabethtown, KY) |  |

**Louisville to Indianapolis** (120 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 54 | Seymour | 50 | I-65 IN | 2.5 | US50 |  |
| 74 | Columbus | 68 | I-65 IN | 2.0 | IN46 |  |

**Indianapolis to Chicago** (190 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 64 | Lafayette | 172 | I-65 IN | 2.9 | IN26 |  |
| 149 | Merrillville | 253 | I-65 IN | 0.9 | US30 |  |
| 158 | Gary | 261 | I-65 IN | 2.1 |  |  |


### I-69

**Indianapolis to Detroit** (315 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 44 | Anderson | 226 | I-69 IN | 3.9 | IN109, IN67 |  |
| 81 | Marion | 264 | I-69 IN | 5.7 | IN18 |  |
| 128 | Fort Wayne | 312 | I-69 IN | 0.6 | US24, US30 |  |
| 164 | Angola | 348 | I-69 IN | 2.5 | US20 |  |
| 186 | Coldwater | 13 | I-69 MI | 1.4 | I-69BL(Coldwater, MI), US12 |  |
| 240 | Jackson | 138 | I-94 MI | 2.2 | US127, US127Bus(Jackson, MI) |  |
| 273 | Ann Arbor | 172 | I-94 MI | 2.2 | I-94BL(Ann Arbor, MI) |  |


### I-70

**Cove Fort to Grand Junction** (250 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 38 | Richfield | 40 | I-70 UT | 1.2 | I-70BL(Richfield, UT), US89 |  |
| 53 | Salina | 56 | I-70 UT | 1.7 | I-70BS(Salina, UT), US50 |  |
| 151 | Green River | 160 | I-70 UT | 1.4 | I-70BL(Green River, UT), US191 |  |
| 238 | Fruita | 19 | I-70 CO | 0.5 | CO340 |  |

**Grand Junction to Denver** (225 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 78 | Glenwood Springs | 116 | I-70 CO | 0.2 | US6, CO82 |  |
| 133 | Vail | 176 | I-70 CO | 0.3 | US6 |  |
| 193 | Idaho Springs | 240 | I-70 CO | 0.4 | US40, US6 |  |

**Denver to Salina** (455 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 90 | Limon | 359 | I-70 CO | 1.0 | I-70BL(Limon, CO), US287 |  |
| 173 | Burlington | 437 | I-70 CO | 1.0 | I-70BL(Burlington, CO), US385 |  |
| 205 | Goodland | 17 | I-70 KS | 1.8 | US24, US24Bus(Goodland, KS) |  |
| 244 | Colby | 53 | I-70 KS | 2.1 | KS25 |  |
| 356 | Hays | 159 | I-70 KS | 1.4 | US183, US40 |  |

**Salina to Kansas City** (185 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 47 | Junction City | 296 | I-70 KS | 1.5 | US40, US40Bus(Junction City, KS) |  |
| 117 | Topeka | 362B | I-70 KS | 0.4 | US40, CATrl |  |
| 142 | Lawrence | 202 | I-70 KS | 1.7 | KSTpk |  |

**Kansas City to St. Louis** (270 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 111 | Boonville | 103 | I-70 MO | 2.6 |  |  |
| 136 | Columbia | 126 | I-70 MO | 1.2 | US40, LCTrl |  |
| 226 | Wentzville | 209 | I-70 MO | 0.4 | US40 |  |

**St. Louis to Indianapolis** (260 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 73 | Vandalia | 63 | I-70 IL | 1.3 | US51 |  |
| 107 | Effingham | 160 | I-70 IL (numbered as I-57) | 1.5 | I-57, IL32 |  |
| 180 | Terre Haute | 7 | I-70 IN | 2.5 | US150, US40 |  |

**Indianapolis to Columbus** (190 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 75 | Richmond | 151 | I-70 IN | 3.0 | US27, US35 |  |
| 118 | Dayton | 33 | I-70 OH | 7.4 | I-75 | W |
| 140 | Springfield | 54 | I-70 OH | 2.2 | OH72 | W |

**Columbus to Pittsburgh** (185 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 55 | Zanesville | 155 | I-70 OH | 0.7 | OH146, OH60 |  |
| 79 | Cambridge | 178 | I-70 OH | 2.3 | OH209 | W |
| 126 | Wheeling | 1A | I-70 WV | 0.6 | US250, US40 |  |
| 156 | Washington | 17 | I-70 PA | 1.1 | PA18 |  |

**Pittsburgh to Baltimore** (225 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 64 | Somerset | 110 | I-70 PA (numbered as I-76) | 0.9 | I-76, PATP |  |
| 113 | Breezewood | 161 | I-76 PA | 1.2 | I-70, PATP |  |
| 166 | Hagerstown | 32 | I-70 MD | 3.5 | US40 |  |
| 188 | Frederick | 54 | I-70 MD | 1.0 | US40, MD85 |  |


### I-71

**Columbus to Cleveland** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 44 | Mount Gilead | 151 | I-71 OH | 6.8 | OH95 |  |
| 62 | Mansfield | 169 | I-71 OH | 4.4 | OH13 |  |
| 79 | Ashland | 186 | I-71 OH | 3.3 | US250, LinHwy |  |
| 112 | Medina | 218 | I-71 OH | 3.6 | OH18 |  |


### I-75

**Tampa to Atlanta** (475 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 97 | Ocala | 352 | I-75 FL | 2.7 | FL40 |  |
| 131 | Gainesville | 384 | I-75 FL | 4.4 | FL24 |  |
| 237 | Valdosta | 16 | I-75 GA | 2.4 | I-75BL(Valdosta, GA), US221 |  |
| 390 | Macon | 164 | I-75 GA | 0.8 | US41Bus(Macon, GA), GA19 |  |

**Atlanta to Chattanooga** (120 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 44 | Cartersville | 288 | I-75 GA | 2.5 | GA113 |  |
| 95 | Dalton | 333 | I-75 GA | 1.9 | GA52 |  |

**Chattanooga to Knoxville** (115 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 27 | Cleveland | 25 | I-75 TN | 2.5 | TN60 |  |
| 54 | Athens | 49 | I-75 TN | 3.5 | TN30 |  |
| 92 | Lenoir City | 81 | I-75 TN | 2.5 | US321, TN95 |  |

**Knoxville to Lexington** (170 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 57 | Jellico | 160 | I-75 TN | 1.0 | US25W |  |
| 88 | Corbin | 29 | I-75 KY | 2.1 | US25E, KY770 |  |
| 148 | Richmond | 87 | I-75 KY | 1.8 | KY876 |  |

**Lexington to Cincinnati** (85 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 17 | Georgetown | 126 | I-75 KY | 1.5 | US62 |  |
| 72 | Florence | 181 | I-75 KY | 1.1 | I-71, KY18 |  |

**Cincinnati to Toledo** (210 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 53 | Dayton | 53 | I-75 OH | 0.5 | OH4 |  |
| 129 | Lima | 125 | I-75 OH | 1.8 | LinHwy, OH117 |  |
| 162 | Findlay | 157 | I-75 OH | 1.2 | OH12, OH12Trk(Findlay) |  |

**Toledo to Detroit** (60 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 22 | Monroe | 14 | I-75 MI | 1.6 | LECT |  |


### I-76

**Pittsburgh to Cleveland** (130 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 18 | Cranberry | 28 | I-76 PA | 0.4 | PATP |  |
| 33 | Beaver Falls | 13 | I-76 PA | 4.3 | PATP |  |
| 54 | Youngstown | 232 | I-76 OH | 9.1 | OHTpk | W |
| 100 | Streetsboro | 187 | I-80 OH | 1.5 | I-480, OHTpk | W |


### I-77

**Columbia to Charlotte** (100 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 74 | Rock Hill | 77 | I-77 SC | 2.5 | US21, SC5 |  |

**Charlotte to Charleston** (250 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 37 | Statesville | 49A | I-77 NC | 1.5 | US70 |  |
| 130 | Wytheville | 73 | I-77 VA (numbered as I-81) | 1.7 | I-81, US11 |  |
| 164 | Princeton | 9 | I-77 WV | 3.0 | US460 |  |
| 198 | Beckley | 44 | I-77 WV | 1.9 | I-64, WV3 |  |

**Charleston to Cleveland** (250 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 75 | Parkersburg | 176 | I-77 WV | 3.3 | US50, WV2 |  |
| 87 | Marietta | 1 | I-77 OH | 1.6 | LCTrl, OH7 |  |
| 192 | Canton | 105 | I-77 OH | 0.9 | US62, LinHwy |  |
| 213 | Akron | 22B | I-77 OH (numbered as I-76) | 1.3 | I-76 |  |


### I-79

**Pittsburgh to Charleston** (220 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 28 | Washington | 19 | I-79 PA (numbered as I-70) | 1.2 | I-70, US19 |  |
| 50 | Waynesburg | 14 | I-79 PA | 1.9 | PA21 |  |
| 72 | Morgantown | 152 | I-79 WV | 1.7 | US19 |  |
| 88 | Fairmont | 137 | I-79 WV | 1.5 | WV310 |  |
| 105 | Clarksburg | 119 | I-79 WV | 3.2 | US50 |  |
| 161 | Sutton | 62 | I-79 WV | 1.7 | US19, WV4 |  |


### I-80

**San Francisco to Sacramento** (85 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 29 | Vallejo | 29A | I-80 CA | 2.4 | US40His(Vallejo), CA29 |  |
| 74 | Davis | 72 | I-80 CA | 0.4 | US40His(Davis) |  |

**Sacramento to Reno** (125 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 34 | Auburn | 119A | I-80 CA | 0.1 | US40His(Auburn), LinHwy |  |
| 96 | Truckee | 186 | I-80 CA | 0.6 | US40His(Truckee), CA89 |  |

**Reno to Elko** (265 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 85 | Lovelock | 106 | I-80 NV | 0.1 | US95, NV398 |  |
| 152 | Winnemucca | 178 | I-80 NV | 0.7 | NV289 |  |
| 201 | Battle Mountain | 231 | I-80 NV | 0.7 | NV305 |  |

**Elko to Salt Lake City** (230 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 50 | Wells | 351 | I-80 NV | 0.7 | I-80BL(Wells, NV), NV223 |  |
| 109 | West Wendover | 410 | I-80 NV | 0.8 | I-80BL(Wendover, UT), US93Alt(Wendover, NV) |  |
| 209 | Tooele | 99 | I-80 UT | 11.4 | UT36 |  |

**Salt Lake City to Rock Springs** (170 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 22 | Park City | 145 | I-80 UT | 6.1 | UT224 |  |
| 76 | Evanston | 5 | I-80 WY | 0.6 | US189, MPTrl |  |
| 154 | Green River | 89 | I-80 WY | 1.1 | I-80BL(Green River, WY), US30 |  |

**Rock Springs to Cheyenne** (260 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 107 | Rawlins | 211 | I-80 WY | 1.6 | I-80BL(Rawlins, WY), US30 |  |
| 210 | Laramie | 313 | I-80 WY | 1.0 | US287 |  |

**Cheyenne to North Platte** (240 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 43 | Pine Bluffs | 401 | I-80 WY | 0.5 | I-80BL(Pine Bluffs, WY), US30 |  |
| 68 | Kimball | 20 | I-80 NE | 1.3 | NE71 | W |
| 111 | Sidney | 59 | I-80 NE | 2.5 | L17J | W |
| 184 | Ogallala | 126 | I-80 NE | 0.9 | US26, NE61 | W |

**North Platte to Omaha** (285 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 98 | Kearney | 272 | I-80 NE | 2.1 | NE44 | W |
| 139 | Grand Island | 312 | I-80 NE | 7.5 | US281, US34 | W |
| 231 | Lincoln | 401 | I-80 NE | 5.0 | I-180, US34 | W |

**Omaha to Des Moines** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 6 | Council Bluffs | 5 | I-80 IA | 2.4 | US6 |  |
| 97 | Stuart | 93 | I-80 IA | 0.7 | US6 |  |

**Des Moines to Chicago** (355 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 30 | Newton | 164 | I-80 IA | 1.9 | US6, IA14 |  |
| 112 | Iowa City | 244 | I-80 IA | 1.8 |  |  |
| 164 | Davenport | 295 | I-80 IA | 5.0 | US61, US61Bus(Davenport, IA) |  |
| 312 | Joliet | 132 | I-80 IL | 0.9 | US52, US66His |  |

**Chicago to Toledo** (240 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 29 | Gary | 14B | I-90 IN | 0.9 | IN53, INTR |  |
| 93 | South Bend | 77 | I-80 IN | 2.7 | I-90, INTR |  |
| 163 | Angola | 144 | I-80 IN | 7.0 | I-90, INTR |  |

**Toledo to Cleveland** (110 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 57 | Sandusky | 118 | I-80 OH | 10.1 | I-90, OHTpk | W |
| 84 | Elyria | 145 | I-80 OH | 1.3 | OHTpk | W |

**Cleveland to New York** (460 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 72 | Youngstown | 228 | I-80 OH | 3.6 | OH11, OH711 |  |
| 142 | Clarion | 62 | I-80 PA | 2.1 | PA66, PA68 | W |
| 239 | State College | 161 | I-80 PA | 12.8 | US220, US220Alt(Milesburg, PA) | W |
| 385 | Stroudsburg | 307 | I-80 PA | 0.3 | US209, PA611 | W |
| 446 | Paterson | 57 | I-80 NJ | 0.6 | NJ19 |  |


### I-81

**Knoxville to Roanoke** (270 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 97 | Kingsport | 57 | I-81 TN | 6.9 | I-26, US23 |  |
| 122 | Bristol | 3 | I-81 VA | 2.1 | I-381, US58 | W |
| 136 | Abingdon | 17 | I-81 VA | 0.7 | US58, US58Alt(Abingdon, VA) | W |
| 196 | Wytheville | 73 | I-81 VA | 1.7 | I-77, US11 | W |
| 242 | Christiansburg | 118 | I-81 VA | 2.1 | US460 | W |

**Roanoke to Harrisburg** (300 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 83 | Staunton | 222 | I-81 VA | 2.5 | US250 | W |
| 109 | Harrisonburg | 247 | I-81 VA | 1.3 | US33 | W |
| 179 | Winchester | 313 | I-81 VA | 1.7 | US17, US50 | W |
| 204 | Martinsburg | 13 | I-81 WV | 1.5 |  |  |
| 224 | Hagerstown | 6 | I-81 MD | 1.8 | US40, NatRd |  |
| 278 | Carlisle | 47 | I-81 PA | 0.9 | PA34 |  |

**Harrisburg to Syracuse** (225 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 89 | Wilkes-Barre | 165 | I-81 PA | 2.3 | PA309, PA309Bus(Wilkes-Barre) |  |
| 107 | Scranton | 185 | I-81 PA | 1.4 | PreBidExpy |  |
| 163 | Binghamton | 13A | I-81 NY | 1.2 | I-86, I-86Fut(Binghamton, NY) |  |
| 198 | Cortland | 52 | I-81 NY | 0.9 | NY13 |  |


### I-84

**Portland to Boise** (395 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 77 | The Dalles | 85 | I-84 OR | 0.6 | ORTrl |  |
| 192 | Pendleton | 209 | I-84 OR | 1.1 | US395, OR37 |  |
| 278 | Baker City | 304 | I-84 OR | 1.3 | OR7, ORTrl |  |
| 344 | Ontario | 376 | I-84 OR | 0.7 | US30, US30Bus(Ontario, OR) |  |

**Boise to Twin Falls** (130 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 46 | Mountain Home | 95 | I-84 ID | 1.4 | I-84BL(Mountain Home, ID), US20 |  |
| 73 | Glenns Ferry | 120 | I-84 ID | 0.6 | I-84BL(Glenns Ferry, ID), US26 |  |

**Twin Falls to Salt Lake City** (205 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 33 | Burley | 208 | I-84 ID | 2.3 | I-84BL(Burley, ID), ID27 |  |
| 104 | Snowville | 7 | I-84 UT | 0.7 | UT30 |  |
| 136 | Tremonton | 40 | I-84 UT | 2.1 | I-84BL(Tremonton, UT), UT102 |  |
| 171 | Ogden | 342 | I-84 UT (numbered as I-15) | 1.7 | I-15, UT53 |  |


### I-85

**Montgomery to Atlanta** (165 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 52 | Auburn | 51 | I-85 AL | 3.8 | US29, AL147 |  |
| 96 | LaGrange | 14 | I-85 GA | 2.9 | US27, GA1 |  |
| 129 | Newnan | 47 | I-85 GA | 3.1 | GA34 |  |

**Atlanta to Charlotte** (260 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 73 | Commerce | 149 | I-85 GA | 3.5 | US441, GA15 |  |
| 157 | Greenville | 48 | I-85 SC | 4.2 | US276 |  |
| 186 | Spartanburg | 75 | I-85 SC | 4.6 | SC9 |  |
| 238 | Gastonia | 17 | I-85 NC | 1.5 | US321 |  |

**Charlotte to Greensboro** (95 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 40 | Salisbury | 76 | I-85 NC | 1.2 | US52 |  |
| 77 | High Point | 111 | I-85 NC | 4.6 |  |  |

**Greensboro to Richmond** (190 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 48 | Durham | 177 | I-85 NC | 1.5 | US15, US15Bus(Durham, NC) |  |
| 83 | Henderson | 214 | I-85 NC | 1.0 | US158, NC39 |  |
| 113 | South Hill | 12 | I-85 VA | 1.3 | US58 |  |
| 168 | Petersburg | 52 | I-95 VA | 0.4 | US460Bus(Petersburg, VA), VA36 |  |


### I-90

**Seattle to Spokane** (260 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 99 | Ellensburg | 109 | I-90 WA | 1.6 | I-90BL(Ellensburg, WA), US97 |  |
| 165 | Moses Lake | 179 | I-90 WA | 2.7 | I-90BL(Moses Lake, WA), US10His(Moses Lake) |  |
| 203 | Ritzville | 220 | I-90 WA | 1.3 | I-90BL(Ritzville, WA), US10His(Ritzville) |  |

**Spokane to Missoula** (195 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 32 | Coeur d'Alene | 12 | I-90 ID | 1.5 | US95 |  |
| 80 | Wallace | 61 | I-90 ID | 0.4 | I-90BL(Wallace, ID) |  |
| 124 | St. Regis | 33 | I-90 MT | 0.2 | MT135 |  |

**Missoula to Butte** (105 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 44 | Drummond | 154 | I-90 MT | 0.4 | US12, SR271 |  |
| 70 | Deer Lodge | 184 | I-90 MT | 1.2 | I-90BL(Deer Lodge, MT) |  |

**Butte to Billings** (220 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 80 | Bozeman | 306 | I-90 MT | 1.3 | I-90BL(Bozeman, MT), LCTrl |  |
| 105 | Livingston | 333 | I-90 MT | 1.4 | US191, US89 |  |
| 138 | Big Timber | 367 | I-90 MT | 1.1 | I-90BL(Big Timber, MT), US191 |  |

**Billings to Buffalo** (150 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 41 | Hardin | 495 | I-90 MT | 1.0 | I-90BL(Hardin, MT), US212 |  |
| 119 | Sheridan | 23 | I-90 WY | 1.1 | US14, US87 |  |

**Buffalo to Rapid City** (195 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 65 | Gillette | 126 | I-90 WY | 0.9 | WY59 |  |
| 123 | Sundance | 187 | I-90 WY | 0.6 | WY585 |  |
| 153 | Spearfish | 12 | I-90 SD | 0.6 | US14, US85 |  |
| 171 | Sturgis | 32 | I-90 SD | 1.0 | I-90BL(Sturgis, SD), US14 |  |

**Rapid City to Sioux Falls** (370 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 58 | Wall | 110 | I-90 SD | 0.4 | I-90BL(Wall, SD), US14 |  |
| 146 | Murdo | 192 | I-90 SD | 0.5 | I-90BL(Murdo, SD), US83 |  |
| 223 | Chamberlain | 263 | I-90 SD | 1.3 |  |  |
| 297 | Mitchell | 332 | I-90 SD | 1.5 | I-90BL(Mitchell, SD), SD37 |  |

**Sioux Falls to Madison** (420 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 56 | Worthington | 43 | I-90 MN | 1.2 | US59 | W |
| 169 | Albert Lea | 157 | I-90 MN | 2.8 |  | W |
| 219 | Rochester | 209 | I-90 MN | 9.5 | US63, MN30 | W |
| 287 | La Crosse | 3 | I-90 WI | 4.3 | US53, GRR |  |
| 370 | Wisconsin Dells | 87 | I-90 WI | 1.7 | I-94, WI13 |  |

**Madison to Chicago** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 36 | Janesville | 175 | I-90 WI | 2.0 | I-39, WI11 |  |
| 63 | Rockford | 15 | I-90 IL | 6.6 | I-39, US51 |  |
| 101 | Elgin | 54 | I-90 IL | 2.1 | IL31 |  |

**Chicago to Cleveland** (350 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 91 | South Bend | 77 | I-80 IN | 2.7 | I-90, INTR |  |
| 240 | Toledo | 64 | I-80 OH | 6.8 | I-90, OHTpk | W |
| 323 | Elyria | 145 | I-90 OH | 2.5 | OH2, OH57 |  |

**Cleveland to Buffalo** (195 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 59 | Ashtabula | 228 | I-90 OH | 2.9 | OH11 |  |
| 103 | Erie | 27 | I-90 PA | 4.7 | PA97 |  |
| 152 | Dunkirk | 59 | I-90 NY | 1.9 | NYST | W |

**Buffalo to Syracuse** (160 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 40 | Batavia | 48 | I-90 NY | 1.4 | NYST | W |
| 71 | Rochester | 46 | I-90 NY | 7.6 | NYST | W |

**Syracuse to Albany** (140 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 50 | Utica | 31 | I-90 NY | 1.6 | NYST | W |
| 120 | Schenectady | 26 | I-90 NY | 4.1 | I-890, NYST | W |

**Albany to Boston** (160 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 80 | Springfield | 51 | I-90 MA | 4.8 | MassPike |  |
| 121 | Worcester | 94 | I-90 MA | 3.9 | MassPike |  |


### I-94

**Billings to Bismarck** (430 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 145 | Miles City | 138 | I-94 MT | 1.3 | US12, LCTrl |  |
| 226 | Glendive | 215 | I-94 MT | 1.5 | I-94BL(Glendive, MT) |  |
| 327 | Dickinson | 61 | I-94 ND | 1.2 | ND22 |  |

**Bismarck to Fargo** (215 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 110 | Jamestown | 258 | I-94 ND | 1.8 | US281, US281Byp(Jamestown, ND) |  |
| 148 | Valley City | 292 | I-94 ND | 0.9 | US52 |  |

**Fargo to Minneapolis** (245 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 58 | Fergus Falls | 54 | I-94 MN | 2.1 | US52, US59 |  |
| 109 | Alexandria | 103 | I-94 MN | 2.9 | US52, MN27 |  |
| 176 | St. Cloud | 167 | I-94 MN | 5.7 | US52, MN15 |  |

**Minneapolis to Madison** (265 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 90 | Eau Claire | 65 | I-94 WI | 2.8 | WI37 | W |
| 168 | Tomah | 143 | I-94 WI | 3.0 | US12 | W |
| 215 | Wisconsin Dells | 87 | I-94 WI (numbered as I-90) | 1.7 | I-90, WI13 | W |

**Madison to Milwaukee** (85 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 23 | Lake Mills | 259 | I-94 WI | 0.8 | WI89 | W |
| 67 | Waukesha | 295 | I-94 WI | 2.8 | WI164 | W |

**Milwaukee to Chicago** (95 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 33 | Kenosha | 342 | I-94 WI | 6.7 | I-41, US41 | W |
| 51 | Waukegan | 11 | I-94 IL | 4.2 | IL120 |  |

**Chicago to Detroit** (270 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 33 | Gary | 10 | I-94 IN | 1.9 | I-80, US6 |  |
| 140 | Kalamazoo | 78 | I-94 MI | 3.5 |  |  |
| 160 | Battle Creek | 98 | I-94 MI | 3.4 | I-194, MI66 |  |
| 230 | Ann Arbor | 172 | I-94 MI | 2.2 | I-94BL(Ann Arbor, MI) |  |


### I-95

**Miami to Jacksonville** (375 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 27 | Fort Lauderdale | 27 | I-95 FL | 1.6 | FL842 | W |
| 72 | West Palm Beach | 70 | I-95 FL | 1.5 | FL704 | W |
| 277 | Daytona Beach | 260C | I-95 FL | 4.6 | US92 | W |
| 337 | St. Augustine | 318 | I-95 FL | 6.0 | FL16 | W |

**Jacksonville to Savannah** (145 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 77 | Brunswick | 36 | I-95 GA | 5.2 | US25, US341 |  |

**Savannah to Richmond** (490 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 189 | Florence | 164 | I-95 SC | 3.2 | US52 |  |
| 278 | Fayetteville | 52 | I-95 NC | 4.3 | NC24 | W |
| 367 | Rocky Mount | 138B | I-95 NC | 5.7 | I-87Fut(Rocky Mount, NC), US64 | W |
| 423 | Emporia | 11 | I-95 VA | 1.2 | US58 |  |
| 466 | Petersburg | 52 | I-95 VA | 0.4 | US460Bus(Petersburg, VA), VA36 |  |

**Richmond to Washington** (110 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 57 | Fredericksburg | 130 | I-95 VA | 2.5 | US17, VA3 |  |
| 89 | Woodbridge | 160 | I-95 VA | 0.9 | VA123 |  |

**Washington to Baltimore** (40 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 17 | Laurel | 33 | I-95 MD | 2.2 | MD198 |  |

**Baltimore to Philadelphia** (100 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 31 | Aberdeen | 85 | I-95 MD | 1.9 | MD22 |  |
| 71 | Wilmington | 7 | I-95 DE | 0.6 | US202, DE52 |  |
| 84 | Chester | 6 | I-95 PA | 0.7 | PA352 |  |

**Philadelphia to New York** (90 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 38 | Trenton | 7A | I-95 NJ | 7.6 | NJTpk |  |
| 62 | New Brunswick | 9 | I-95 NJ | 2.5 | NJTpk |  |
| 84 | Newark | 14 | I-95 NJ | 2.3 | I-78, NJTP |  |

(New York itself was signed as exit 15X until Dec 28. That is the exit of a railway station in the marshes at Secaucus; the way into New York is 16E, Route 495 to the Lincoln Tunnel.)

**New York to Boston** (215 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 31 | Stamford | 8 | I-95 CT | 0.4 |  |  |
| 68 | New Haven | 47 | I-95 CT | 0.9 |  |  |
| 113 | New London | 84 | I-95 CT | 0.8 | US1, CT32 |  |
| 167 | Providence | 37A | I-95 RI | 0.4 | US1, US6 |  |

**Boston to Portland** (110 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 42 | Newburyport | 86 | I-95 MA | 2.0 | MA113 |  |
| 62 | Portsmouth | 7 | I-95 NH | 0.9 |  |  |
| 89 | Kennebunk | 25 | I-95 ME | 1.9 | METP |  |

**Portland to Bangor** (125 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 57 | Augusta | 109 | I-95 ME | 1.5 | METP |  |
| 76 | Waterville | 130 | I-95 ME | 1.4 | ME104 |  |


### US-93

**Kingman to Las Vegas** (105 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 71 | Boulder City | 2 | I-11 NV | 4.0 | US93, US93Bus(Boulder City, NV) |  |
| 92 | Henderson | 23 | I-11 NV | 1.9 | I-215, US93 |  |


### FL Turnpike

**Orlando to Miami** (235 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 68 | Yeehaw Junction | 193 | FL Turnpike FL | 0.5 |  | W |
| 110 | Fort Pierce | 152 | FL Turnpike FL | 5.3 |  | W |
| 165 | West Palm Beach | 99 | FL Turnpike FL | 5.3 |  | W |
| 208 | Fort Lauderdale | 58 | FL Turnpike FL | 4.9 |  | W |


### Garden State Parkway

**New York to Atlantic City** (125 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 17 | Elizabeth | 13 | NJ Turnpike | 1.6 | I-278 | W |
| 45 | Red Bank | 109 | Garden State Parkway | 2.0 | CR520 | W |
| 73 | Toms River | 82 | Garden State Parkway | 0.8 | NJ37 | W |
| 91 | Long Beach Island | 63 | Garden State Parkway | 7.1 | NJ72 | W |


### AC Expressway

**Philadelphia to Atlantic City** (60 miles)

| Mile | Town | Exit | On | Distance | Crossing | |
|---|---|---|---|---|---|---|
| 22 | Williamstown | 38 | AC Expressway | 1.8 | CR536Spur | W |
| 32 | Hammonton | 28 | AC Expressway | 2.1 | NJ54 | W |
| 43 | Egg Harbor | 17 | AC Expressway | 2.2 | NJ50 | W |


## The two roads to Atlantic City

Measured along the highways: 123 miles from the Lincoln Tunnel, 61 from the middle of Philadelphia by the Walt Whitman Bridge. In the game 125 and 60.

| Game mile | Highway | Its real miles | Signed |
|---|---|---|---|
| New York, 0 to 3 | the tunnel and Route 495 to the Turnpike | none | SOUTH |
| 3 to 25 | New Jersey Turnpike | 113.3 to 91.0 | SOUTH |
| 25 to 118 | Garden State Parkway | 129.5 to 37.2 | SOUTH |
| 118 to 125 | Atlantic City Expressway | 7.2 to 0 | EAST |
| Philadelphia, 0 to 7 | I-76 | 344 to 351 | EAST |
| 7 to 9 | I-76 in New Jersey | none | EAST |
| 9 to 16 | Route 42 | 13.2 to 6.3 | SOUTH |
| 16 to 60 | Atlantic City Expressway | 44.2 to 0 | EAST |

`dir` on a post is there because these highways count against their number: the Expressway runs east while its miles go down.

Where the game bends the real roads:

- The state line comes at mile 3 out of New York. Really it is in the middle of the Lincoln Tunnel, under two miles from the start.
- The first 3 miles are signed as the New Jersey Turnpike. Really they are the tunnel and Route 495.
- I-76 in New Jersey has no mile markers: it is 3 miles long and counts the other way. In the game it is 2.
- Route 42 begins at mile 13.2, not 14.3.
- Atlantic City is exit 2, US-40 and US-322 at the edge of the city, on both roads. Exit 1 is only the ramps to the convention center and the marina.
- The Pine Barrens begin at mile 56 out of New York and at mile 20 out of Philadelphia, some miles early. The marsh begins at one place on each road, mile 93 and mile 45. Really the pines and the marsh lie in and out of each other from the Mullica River on, and the Expressway meets the marsh 6 miles before the city.
- The sea comes right up to the road, always on the left. Really the Expressway ends a few blocks from the beach.

The sights, and where they really stand:

| In the game | Mile from New York | Mile from Philadelphia | Really |
|---|---|---|---|
| Toll plaza in the pines | 86 | 42 | The Parkway has one southbound at its mile 68.6 and one northbound at 53.5, the Expressway one at 17.4 (game mile 43). In the game one plaza on each road stands over both directions |
| Fire tower | 91 | 27 | Bass River's by the Parkway (game mile 102) and Blue Anchor's by exit 33 of the Expressway (27) |
| Blueberry farm | | 31 | Hammonton, all round exit 28 |
| Wind farm in the marsh | 97 | 46 | five turbines at the edge of the city |
| Mullica River, Beach Thorofare | 106 | 51 | the river at the Parkway's mile 49 (game mile 105), the thorofare half a mile before the city |
| Lighthouse | 114 | 54 | the north end of the city |
| Pier with the wheel | 116 | 55 | on the boardwalk |
| Casinos on the boardwalk | 117 | 56 | along the boardwalk and by the marina |
| Wooden elephant | 120 | 57 | the beach at Margate, 5 miles south of the pier |

None of them is a likeness: the tower, the lighthouse, the elephant, the pier, the plaza and the casinos are our own designs, with names we made up or none.


## The ends of each road

The exit number of the town itself where a road starts and ends ("ends" in data/world.json), from the same source: the numbered interchange nearest the middle of the town on that highway. They are on the depot exit signs. A dash means the highway has no exit numbers there, and the sign then shows no number.

| Road | Between | Exit at the first | Exit at the second |
|---|---|---|---|
| I-5 | San Diego to Los Angeles | 16B | 135A |
| I-5 | Los Angeles to Sacramento | 135A | 519B |
| I-5 | Sacramento to Redding | 519B | 678 |
| I-5 | Redding to Portland | 678 | 301 |
| I-5 | Portland to Seattle | 301 | 165 |
| I-8 | San Diego to Yuma | 4A | 172 |
| I-8 | Yuma to Tucson | 172 | 258 |
| I-10 | Los Angeles to Phoenix | 135A | 144B |
| I-10 | Phoenix to Tucson | 144B | 258 |
| I-10 | Tucson to Las Cruces | 258 | 140 |
| I-10 | Las Cruces to El Paso | 140 | 19A |
| I-10 | El Paso to Van Horn | 19A | 140A |
| I-10 | Van Horn to San Antonio | 140A | 155B |
| I-10 | San Antonio to Houston | 155B | 769A |
| I-10 | Houston to New Orleans | 769A | 235B |
| I-10 | New Orleans to Mobile | 235B | 26B |
| I-10 | Mobile to Tallahassee | 26B | 199 |
| I-10 | Tallahassee to Jacksonville | 199 | 362 |
| I-15 | San Diego to Barstow | 6B | 183 |
| I-15 | Barstow to Las Vegas | 183 | 44 |
| I-15 | Las Vegas to Cove Fort | 44 | 132 |
| I-15 | Cove Fort to Salt Lake City | 132 | 306 |
| I-15 | Salt Lake City to Idaho Falls | 306 | 118 |
| I-15 | Idaho Falls to Butte | 118 | 126 |
| I-17 | Phoenix to Flagstaff | 196 | 341 |
| I-20 | Van Horn to Midland | 140A | 136 |
| I-20 | Midland to Abilene | 136 | 288 |
| I-20 | Abilene to Dallas | 288 | 45A |
| I-20 | Dallas to Shreveport | 429A | 19A |
| I-20 | Shreveport to Jackson | 19A | 45B |
| I-20 | Jackson to Birmingham | 45B | 124D |
| I-20 | Birmingham to Atlanta | 126A | 57 |
| I-20 | Atlanta to Columbia | 57 | 65 |
| I-25 | Las Cruces to Albuquerque | 3 | 224A |
| I-25 | Albuquerque to Santa Fe | 224A | 284 |
| I-25 | Santa Fe to Raton | 284 | 452 |
| I-25 | Raton to Pueblo | 452 | 97B |
| I-25 | Pueblo to Denver | 97B | 210A |
| I-25 | Denver to Cheyenne | 210A | 10 |
| I-25 | Cheyenne to Casper | 10 | 187 |
| I-25 | Casper to Buffalo | 187 | 299 |
| I-27 | Lubbock to Amarillo | 3 | 653B |
| I-29 | Kansas City to Omaha | 3 | 53B |
| I-29 | Omaha to Sioux Falls | 53B | 79 |
| I-29 | Sioux Falls to Fargo | 79 | 65 |
| I-30 | Dallas to Little Rock | 45A | 140 |
| I-35 | Laredo to San Antonio | 1A | 155B |
| I-35 | San Antonio to Austin | 155B | 234C |
| I-35 | Austin to Dallas | 234C | 429A |
| I-35 | Dallas to Oklahoma City | 429A | 126 |
| I-35 | Oklahoma City to Wichita | 126 | 45 |
| I-35 | Wichita to Kansas City | 50 | 2E |
| I-35 | Kansas City to Des Moines | 2E | 135 |
| I-35 | Des Moines to Minneapolis | 135 | 17C |
| I-35 | Minneapolis to Duluth | - | 256B |
| I-40 | Barstow to Kingman | 1 | 48 |
| I-40 | Kingman to Flagstaff | 48 | 198 |
| I-40 | Flagstaff to Gallup | 198 | 22 |
| I-40 | Gallup to Albuquerque | 22 | 159A |
| I-40 | Albuquerque to Amarillo | 159A | 70 |
| I-40 | Amarillo to Oklahoma City | 70 | 150 |
| I-40 | Oklahoma City to Little Rock | 150 | 153A |
| I-40 | Little Rock to Memphis | 153A | 1A |
| I-40 | Memphis to Nashville | 1A | 209 |
| I-40 | Nashville to Knoxville | 209 | 387A |
| I-40 | Knoxville to Greensboro | 387A | 222 |
| I-40 | Greensboro to Raleigh | 222 | 299 |
| I-44 | Oklahoma City to Tulsa | 119 | 225 |
| I-44 | Tulsa to Springfield | 225 | 77 |
| I-44 | Springfield to St. Louis | 77 | 291B |
| I-55 | New Orleans to Jackson | 235B | 96A |
| I-55 | Jackson to Memphis | 96A | 12 |
| I-55 | Memphis to St. Louis | 12 | 291A |
| I-55 | St. Louis to Chicago | 291A | 292 |
| I-64 | St. Louis to Louisville | 39A | 4 |
| I-64 | Louisville to Lexington | 4 | 81 |
| I-64 | Lexington to Charleston | 81 | 100A |
| I-64 | Charleston to Richmond | 100A | 76B |
| I-65 | Mobile to Montgomery | 5B | 171 |
| I-65 | Montgomery to Birmingham | 171 | 261D |
| I-65 | Birmingham to Nashville | 261D | 209 |
| I-65 | Nashville to Louisville | 209 | 136B |
| I-65 | Louisville to Indianapolis | 136B | 111 |
| I-65 | Indianapolis to Chicago | 111 | 53A |
| I-70 | Cove Fort to Grand Junction | 1 | 31 |
| I-70 | Grand Junction to Denver | 37 | 275A |
| I-70 | Denver to Salina | 275A | 252 |
| I-70 | Salina to Kansas City | 252 | 2J |
| I-70 | Kansas City to St. Louis | 2J | 249 |
| I-70 | St. Louis to Indianapolis | 249 | 111 |
| I-70 | Indianapolis to Columbus | 111 | 100B |
| I-70 | Columbus to Pittsburgh | 100B | 71A |
| I-70 | Pittsburgh to Baltimore | 71B | 94 |
| I-75 | Tampa to Atlanta | 44A | 248A |
| I-75 | Atlanta to Chattanooga | 248A | 2 |
| I-75 | Chattanooga to Knoxville | 2 | 385 |
| I-75 | Knoxville to Lexington | 385 | 108 |
| I-75 | Lexington to Cincinnati | 108 | 2B |
| I-75 | Cincinnati to Toledo | 2B | 203A |
| I-75 | Toledo to Detroit | 203A | 50 |
| I-77 | Columbia to Charlotte | 5 | 10B |
| I-77 | Charlotte to Charleston | 10B | 100A |
| I-77 | Charleston to Cleveland | 100A | 163A |
| I-80 | San Francisco to Sacramento | 1C | 83 |
| I-80 | Sacramento to Reno | 83 | 13 |
| I-80 | Reno to Elko | 13 | 301 |
| I-80 | Elko to Salt Lake City | 301 | 306 |
| I-80 | Salt Lake City to Rock Springs | 306 | 107 |
| I-80 | Rock Springs to Cheyenne | 107 | 362 |
| I-80 | Cheyenne to North Platte | 362 | 177 |
| I-80 | North Platte to Omaha | 177 | 454 |
| I-80 | Omaha to Des Moines | 454 | 135 |
| I-80 | Des Moines to Chicago | 135 | 53A |
| I-80 | Chicago to Toledo | 53A | - |
| I-80 | Toledo to Cleveland | - | 171A |
| I-80 | Cleveland to New York | 163A | - |
| I-81 | Knoxville to Roanoke | 387A | 143 |
| I-81 | Roanoke to Harrisburg | 143 | 67 |
| I-81 | Harrisburg to Syracuse | 67 | 81A |
| I-84 | Portland to Boise | 1 | 53 |
| I-84 | Boise to Twin Falls | 53 | 173 |
| I-84 | Twin Falls to Salt Lake City | 173 | 306 |
| I-85 | Montgomery to Atlanta | 1A | 248A |
| I-85 | Atlanta to Charlotte | 248A | 37 |
| I-85 | Charlotte to Greensboro | 37 | 128 |
| I-85 | Greensboro to Richmond | 128 | 76B |
| I-90 | Seattle to Spokane | 2 | 280B |
| I-90 | Spokane to Missoula | 280B | 104 |
| I-90 | Missoula to Butte | 104 | 126 |
| I-90 | Butte to Billings | 126 | 450 |
| I-90 | Billings to Buffalo | 452 | 56B |
| I-90 | Buffalo to Rapid City | 56B | 57 |
| I-90 | Rapid City to Sioux Falls | 57 | 399 |
| I-90 | Sioux Falls to Madison | 399 | 138 |
| I-90 | Madison to Chicago | 138 | 53A |
| I-90 | Chicago to Cleveland | 53A | 171A |
| I-90 | Cleveland to Buffalo | 171A | 53 |
| I-90 | Buffalo to Syracuse | 53 | 36 |
| I-90 | Syracuse to Albany | 36 | 6 |
| I-90 | Albany to Boston | 6 | 134 |
| I-94 | Billings to Bismarck | - | 159 |
| I-94 | Bismarck to Fargo | 159 | 351 |
| I-94 | Fargo to Minneapolis | 351 | 233C |
| I-94 | Minneapolis to Madison | 233C | 240 |
| I-94 | Madison to Milwaukee | 240 | 310C |
| I-94 | Milwaukee to Chicago | 310C | 53A |
| I-94 | Chicago to Detroit | 53A | 215A |
| I-95 | Miami to Jacksonville | 2A | 353C |
| I-95 | Jacksonville to Savannah | 353C | - |
| I-95 | Savannah to Richmond | - | 76B |
| I-95 | Richmond to Washington | 76B | - |
| I-95 | Washington to Baltimore | - | 54 |
| I-95 | Baltimore to Philadelphia | 54 | 22A |
| I-95 | Philadelphia to New York | 22A | 16E |
| I-95 | New York to Boston | - | 17A |
| I-95 | Boston to Portland | 17A | 46 |
| I-95 | Portland to Bangor | 46 | 184 |
| I-4 | Tampa to Orlando | 1 | 83 |
| I-4 | Orlando to Jacksonville | 83 | 353C |
| FL Turnpike | Orlando to Miami | 259 | 2A |
| I-15 | Los Angeles to Barstow | 135A | 183 |
| I-45 | Dallas to Houston | 284A | 48A |
| I-71 | Columbus to Cleveland | 100B | 247 |
| I-76 | Pittsburgh to Cleveland | 1D | 163A |
| I-24 | Chattanooga to Nashville | 178 | 48 |
| I-22 | Birmingham to Memphis | 261D | 12 |
| I-5 | San Francisco to Los Angeles | 1C | 135A |
| I-69 | Indianapolis to Detroit | 2 | 215A |
| I-79 | Pittsburgh to Charleston | 71A | 1 |
| Garden State Parkway | New York to Atlantic City | 16E | 2 |
| AC Expressway | Philadelphia to Atlantic City | 345 | 2 |
| US-93 | Kingman to Las Vegas | 67 | 75A |