// Where the road goes: how far the world at a distance along the road is moved aside (x) and up (y) from straight and flat, and how
// steep the road is there (z). scripts/run_bend.gd writes it every frame: a pixel every BEND_STEP metres, from BEND_BACK behind the car.
uniform sampler2D bend_map : filter_nearest, repeat_disable, hint_default_black;
const float BEND_BACK = 78.0;
const float BEND_STEP = 6.0;
const float BEND_LAST = 142.999;

vec3 road_bend(float z) {
    float f = min((BEND_BACK - z) / BEND_STEP, BEND_LAST);
    int i = int(max(f, 0.0));      // (further back than the picture knows it goes straight on)
    return mix(texelFetch(bend_map, ivec2(i, 0), 0).xyz, texelFetch(bend_map, ivec2(i + 1, 0), 0).xyz, f - float(i));
}
