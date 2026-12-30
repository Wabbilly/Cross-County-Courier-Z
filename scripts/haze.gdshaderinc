// The haze of the country, for whatever stands in it far off (scripts/haze.gd says who).
// Why not the engine's own: this renderer draws the sun in a pass of its own and adds that on top of the rest, both already in the colours of the screen. Haze and sun together come out
// brighter than either: a red mesa a quarter of the way into the haze shone white, and the land glowed in a band before it was gone (until Dec 29). Here the eye gets what it expects:
// at "h" of the haze a thing looks like (1 - h) of itself and h of the haze. For that the haze has to know what the light of the sky alone makes of the thing.
// How: vertex() sets misty = haze(haze_at(metres from the eye), about the colour of the thing there), fragment() says FOG = misty. Haze changes slowly, so once a corner is enough.
uniform vec3 haze_air = vec3(0.8);                      // its colour, as below
uniform vec3 haze_sky = vec3(0.4);                      // the light of the sky without the sun, as below,
uniform vec3 haze_under = vec3(0.1);                    // and as it is
uniform vec3 fog_ends = vec3(690.0, 1.5, 0.001);        // where the haze of the land is complete, its curve, and how thick plain air is
const float SEEN = 0.42;                                // light to this power is about how bright the screen shows it (its tone curve and the screen's own)
varying vec4 misty;

float haze_at(float dist) { return pow(smoothstep(0.0, fog_ends.x, dist), fog_ends.y); }      // the same as the engine's (RunScenery.haze_of)

vec4 haze(float h, vec3 paint) {
    float left = max(1.0 - h, 0.0);      // (a hair under 0 would be no number at all on some graphics chips)
    float k = pow(left, 1.0 / SEEN);
    vec3 both = pow(pow(max(paint, vec3(0.0)), vec3(SEEN)) * haze_sky * left + haze_air * h, vec3(1.0 / SEEN));
    return vec4(max(both - paint * haze_under * k, vec3(0.0)) / max(1.0 - k, 0.0001), 1.0 - k);
}
