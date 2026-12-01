#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Optical glass lighting for the obsidian orb core.
//
// Lit to match the reference renders in Shared/WidgetOrbs.xcassets: a key light
// high on the upper-left, its sharp specular on the front face, a fresnel lift
// toward the rim, and refracted light pooling on the lower-right inner wall.
// Everything is a single luminance term, so the result stays pure monochrome.
//
// position  pixel position inside the orb layer, in points
// color     premultiplied source colour (the radial obsidian core)
// size      orb diameter, in points, for both axes
// phase     ambient phase in radians, periodic on the 5.6 s breath
// tilt      device tilt, -1...1 per axis (OrbTiltSource)
// touch     finger position in -1...1 orb space
// press     0 (no finger) ... 1 (finger fully down)
// light     0 (dormant) ... 1 (day complete): brightens rim and refraction
[[ stitchable ]] half4 obsidianGlass(float2 position,
                                     half4 color,
                                     float2 size,
                                     float phase,
                                     float2 tilt,
                                     float2 touch,
                                     float press,
                                     float light) {
    if (color.a <= 0.0h) {
        return color;
    }

    float2 p = (position / size) * 2.0 - 1.0;     // -1...1, y pointing down
    float r2 = dot(p, p);
    if (r2 >= 1.0) {
        return color;
    }

    float z = sqrt(1.0 - r2);
    float3 n = float3(p.x, -p.y, z);              // sphere normal, y up
    float3 view = float3(0.0, 0.0, 1.0);

    // Key light: upper-left, drifting on the ambient breath and swung by tilt.
    float3 key = normalize(float3(-0.70 + 0.08 * sin(phase) - 0.45 * tilt.x,
                                   0.66 + 0.06 * cos(phase) + 0.40 * tilt.y,
                                   0.30));
    float3 halfway = normalize(key + view);
    float specular = pow(saturate(dot(n, halfway)), 160.0);
    float sheen = pow(saturate(dot(n, halfway)), 14.0);

    // Refraction pool on the opposite inner wall, moving against the key light.
    float2 poolCentre = float2(0.54 + 0.04 * sin(phase) + 0.18 * tilt.x,
                               0.56 - 0.03 * cos(phase) + 0.16 * tilt.y);
    float2 pool = p - poolCentre;
    float poolFalloff = exp(-dot(pool, pool) * 11.0);
    float ripple = sin(p.x * 9.0 + p.y * 5.0 + phase)
                 * sin(p.y * 11.0 - p.x * 3.0 - 2.0 * phase);
    float caustic = poolFalloff * (0.62 + 0.38 * ripple);

    // Fresnel: glass stays black inside and brightens only near the rim.
    float fresnel = pow(1.0 - z, 4.0);

    // Finger contact: a soft bloom gathers under the fingertip.
    float2 toTouch = p - touch;
    float bloom = exp(-dot(toTouch, toTouch) * 9.0) * press;

    float lum = specular * 0.30
              + sheen * 0.02
              + caustic * (0.06 + 0.08 * light)
              + fresnel * (0.16 + 0.12 * light)
              + bloom * 0.10;

    half3 rgb = color.rgb + half3(lum) * color.a;
    return half4(min(rgb, half3(color.a)), color.a);
}
