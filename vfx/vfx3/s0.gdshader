// Gerado pelo THERION VFX STUDIO (three.js GLSL -> Godot 4 spatial)
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float uProgress = 0.8832095952486329;
uniform float uLayer = 0.0;
uniform float uFlare = 0.75;
uniform float uRadMul = 1.7;
uniform float uDrift = 2.25;
uniform float uLift = 0.2;
uniform float uOpacityF = 0.18204163921956695;
uniform float uErosion = 1.25;
uniform float uAccent = 1.15;
uniform vec3 col0 : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 col1 : source_color = vec3(1.0, 0.9761875, 0.7907500000000001);
uniform vec3 col2 : source_color = vec3(0.9104999999999999, 0.8141875, 0.6345000000000001);
uniform vec3 col3 : source_color = vec3(0.827875, 0.7373125000000001, 0.5346250000000001);
uniform float uRib = 10.0;
varying vec2 vUv;
varying vec3 vNormalW;
varying vec3 vWorldPos;

vec3 _lin(vec3 c) { return mix(c / 12.92, pow((c + vec3(0.055)) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
vec3 _srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - vec3(0.055), step(vec3(0.0031308), c)); }

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}
float vnoise2(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = hash21(i);
  float b = hash21(i + vec2(1.0, 0.0));
  float c = hash21(i + vec2(0.0, 1.0));
  float d = hash21(i + vec2(1.0, 1.0));
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm2(vec2 p) {
  return 0.62 * vnoise2(p) + 0.38 * vnoise2(p * 2.17 + vec2(7.3, 13.1));
}

void vertex() {
      vUv = UV;
      vec3 p = VERTEX;

      
      float erupt = 1.0 - pow(1.0 - clamp(uProgress * 2.5, 0.0, 1.0), 2.2);
      p.y *= mix(0.42, 1.24, erupt) * uFlare;
      p.xz *= mix(0.76, 1.18, erupt) * uRadMul;

      
      float drift = smoothstep(0.24, 1.0, uProgress);
      p.x -= drift * (0.48 + 0.14 * UV.y) * uDrift;
      p.y += drift * (0.28 * UV.y) * uLift;

      vec4 wp = MODEL_MATRIX * vec4(p, 1.0);
      vWorldPos = wp.xyz;
      vNormalW = normalize(mat3(MODEL_MATRIX) * NORMAL);
      VERTEX = (inverse(MODEL_MATRIX) * (wp)).xyz;
}

void fragment() {
	vec3 uC0 = _srgb(col0);
	vec3 uC1 = _srgb(col1);
	vec3 uC2 = _srgb(col2);
	vec3 uC3 = _srgb(col3);
      
      float ribWave = 0.5 + 0.5 * sin(vUv.x * uRib + vUv.y * 7.0 + uLayer * 2.1);
      float n = fbm2(vec2(vUv.x * 16.0 + uLayer * 3.1, vUv.y * 5.0 - uProgress * 1.8));
      float shard = clamp(ribWave * 0.52 + n * 0.62, 0.0, 1.0);

      
      float midTear = smoothstep(0.08, 0.35, vUv.y) * (1.0 - smoothstep(0.45, 0.85, vUv.y));
      float baseCut = (1.0 - smoothstep(0.0, 0.52, vUv.y)) * smoothstep(0.28, 0.88, uProgress) * 0.62;
      float lateFade = smoothstep(0.32, 0.98, uProgress) * (0.86 + 0.22 * midTear);
      float thresh = (baseCut + lateFade - 0.08 + uLayer * 0.06) * uErosion;
      if (shard < thresh) discard;

      
      vec3 cCream = uC0; vec3 cSand = uC1; vec3 cTaupe = uC2; vec3 cShadow = uC3;

      
      vec3 ldir = normalize(vec3(-0.45, 0.55, 0.70));
      float ndotl = dot(normalize(vNormalW), ldir) * 0.5 + 0.5;
      float zDepthBias = clamp(vWorldPos.z * 0.38, -0.34, 0.34);
      
      float cool = smoothstep(0.38, 0.72, uProgress) * 0.38;
      float shade = clamp(ndotl * 0.52 + zDepthBias + n * 0.14 - uLayer * 0.12 - cool, 0.0, 1.0);

      vec3 col = cShadow;
      if (shade > 0.62) col = cCream;
      else if (shade > 0.42) col = cSand;
      else if (shade > 0.22) col = cTaupe;

      float rim = (1.0 - smoothstep(0.0, 0.07, shard - thresh)) * 0.16 * uAccent;
      col *= (1.0 - rim);

      ALBEDO = _lin(col); ALPHA = clamp((1.0) * uOpacityF, 0.0, 1.0);
}
