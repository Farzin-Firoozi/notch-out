// The far view behind the page: mountains, a lake and a sky, drawn by one fragment shader.
// `focus` is the point of it all: at 0 the view is a blur of light, at 1 it is sharp.
window.World = (() => {
  const canvas = document.getElementById('world')
  const gl = canvas.getContext('webgl', { antialias: false, alpha: false, powerPreference: 'low-power' })
  // Without WebGL the CSS gradient stays.
  if (!gl) { const still = document.createElement('div'); still.id = 'world'; canvas.replaceWith(still); document.getElementById('shade').hidden = false; return { draw() {} } }

  const fragment = `
  precision highp float;
  uniform vec2 R, P; uniform float T, F, D, Z, S;
  // smoothstep that may also run downwards, which the built-in one does not promise.
  float ease(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0., 1.); return t * t * (3. - 2. * t); }
  float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
  float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
  float n1(float x) { float i = floor(x), f = fract(x); f = f * f * (3. - 2. * f); return mix(h1(i), h1(i + 1.), f); }
  // Fine detail fades out with the focus, as it does in a lens.
  float ridge(float x, float seed) {
    x += seed * 37.7; float a = .5, s = 0.;
    for (int k = 0; k < 7; k++) {
      float keep = k < 2 ? 1. : ease(.0, .9, F);
      s += a * mix(.5, 1. - abs(2. * n1(x) - 1.), keep);
      x = x * 2.03 + 11.3; a *= .47;
    }
    return s;
  }
  // Night, dawn, day, dusk, night.
  vec3 pal(vec3 n, vec3 a, vec3 d, vec3 u) {
    float t = clamp(D, 0., 1.) * 4.;
    vec3 c = mix(n, a, ease(0., 1., t)); c = mix(c, d, ease(1., 2., t)); c = mix(c, u, ease(2., 3., t)); return mix(c, n, ease(3., 4., t));
  }
  void main() {
    vec2 uv = gl_FragCoord.xy / R;
    float aspect = max(R.x / R.y, .62);
    vec2 p = vec2((uv.x - .5) * aspect, uv.y);
    const float shore = .25;
    p = (p - vec2(0., .4)) / Z + vec2(0., .4);
    float depth = shore - p.y, wet = ease(-.001, .001, depth);
    if (depth > 0.) {
      p.y = shore + depth * 1.15;
      p.x += (n1(depth * 130. / (.25 + depth * 3.) - T * .9) - .5) * .05 * (.15 + depth * 3.) * F;
    }
    vec3 zen = pal(vec3(.012, .02, .065), vec3(.10, .17, .37), vec3(.12, .34, .62), vec3(.12, .10, .28));
    vec3 hor = pal(vec3(.06, .09, .2), vec3(1., .63, .44), vec3(.62, .8, .9), vec3(.98, .42, .3));
    vec3 mid = pal(vec3(.03, .05, .13), vec3(.46, .4, .54), vec3(.34, .58, .78), vec3(.46, .22, .38));
    float y = clamp((p.y - shore) / (1. - shore), 0., 1.);
    vec3 col = mix(hor, mid, ease(.12, .52, y)); col = mix(col, zen, ease(.42, 1., y));

    // Sun: low at dawn and dusk, high and pale by day.
    float light = ease(.06, .22, D) * (1. - ease(.78, .94, D));
    vec2 sun = vec2(mix(-.34, .42, ease(.15, .85, D)), shore + .2 + .42 * sin(clamp((D - .16) / .68, 0., 1.) * 3.1416));
    float sd = length(p - sun), sr = mix(.13, .034, F);
    float high = ease(.3, .5, D) * (1. - ease(.55, .72, D));
    vec3 sunlight = mix(vec3(1., .62, .34), vec3(1., .95, .84), high);
    float disc0 = ease(sr, sr * mix(.1, .9, F), sd) * mix(.4, 1., F) * light, glare = disc0;
    col += sunlight * light * (exp(-sd * 4.2) * .34 + exp(-sd * 16.) * .4);
    col = mix(col, mix(vec3(1., .9, .72), vec3(1., .99, .95), high) * 1.08, disc0);

    // Stars.
    float dark = 1. - ease(.03, .2, D) + ease(.82, 1., D);
    vec2 g = p * 95., c = floor(g); float s = h2(c);
    vec2 o = vec2(h2(c + 3.1), h2(c + 7.7)) * .6 + .2;
    col += step(.955, s) * ease(.12, .0, length(fract(g) - o)) * dark * F * ease(.3, .75, y) * (.55 + .45 * sin(T * 1.4 + s * 400.));

    // Soft clouds.
    float cl = n1(p.x * 2.2 + T * .012) * n1(p.x * 5. - T * .008 + 4.) ;
    col = mix(col, hor, cl * .5 * ease(.22, .0, abs(y - .46 - .06 * n1(p.x * 3.))) * (.25 + light * .5));

    vec3 near = pal(vec3(.008, .012, .03), vec3(.035, .05, .115), vec3(.03, .11, .16), vec3(.045, .025, .075));
    for (int i = 0; i < 5; i++) {
      float f = float(i) / 4.;
      float par = P.x * (.006 + f * .03);
      float x = p.x + par;
      float h = shore + mix(.2, -.012, f) + (ridge(x * mix(1.25, 2.6, f), float(i) + 2.) - .42) * mix(.46, .15, f);
      float b = mix(.085, .0013, F) * mix(1., .7, f);
      float m = ease(h + b, h - b, p.y);
      vec3 haze = mix(hor, mid, .55);
      vec3 lay = mix(haze * .82, near, pow(f, .62) * .93 + .07);
      // Mist gathers at each foot.
      lay = mix(lay, haze, (1. - f) * .55 * (1. - ease(shore, max(h, shore + .03), p.y)));
      col = mix(col, lay, m); glare *= 1. - m;
    }
    // Lights on the far shore. Out of focus they swell into discs.
    for (int i = 0; i < 18; i++) {
      float q = float(i);
      vec2 l = vec2((h1(q + .3) - .5) * 2.1 + P.x * .03, shore + .006 + h1(q + 9.1) * .05 * (1. + (1. - F) * 5.));
      float r = mix(.03 + .055 * h1(q + 4.), .0022, F), d = length(p - l);
      float disc = ease(r, r * mix(.86, .2, F), d) * mix(.17 + .09 * ease(r * .7, r, d), 1., F) + exp(-d * 90.) * .35 * F;
      vec3 tint = mix(vec3(1., .72, .38), vec3(1., .88, .7), h1(q + 2.));
      col += tint * disc * mix(dark, 1., (1. - F) * .5) * (.75 + .25 * sin(T * .7 + q * 9.));
    }
    if (wet > 0.) col = mix(col, near * 1.4 + zen * .2, .3 + .25 * ease(0., .25, depth)) + hor * .05 * light;
    col = mix(col, col * (hor * .6 + .7), ease(.012, 0., abs(depth)) * .4 * F);
    // Dims the view behind text, but never the sun.
    col = mix(col, vec3(.014, .021, .045), S * (1. - glare * .85));
    vec2 v = uv - .5; col *= 1. - dot(v, v) * .62;
    col += (h2(gl_FragCoord.xy + fract(T)) - .5) / 90.;
    gl_FragColor = vec4(col, 1.);
  }`
  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, 'attribute vec2 a; void main() { gl_Position = vec4(a, 0., 1.); }'], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(type)
    gl.shaderSource(shader, source); gl.compileShader(shader)
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(shader))
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program); gl.useProgram(program)
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
  gl.enableVertexAttribArray(0); gl.bindAttribLocation(program, 0, 'a'); gl.linkProgram(program); gl.useProgram(program)
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0)
  const at = Object.fromEntries(['R', 'P', 'T', 'F', 'D', 'Z', 'S'].map(n => [n, gl.getUniformLocation(program, n)]))

  let quality = Math.min(devicePixelRatio || 1, 1.5), slow = 0, last = 0
  function resize() {
    const w = Math.round(canvas.clientWidth * quality), h = Math.round(canvas.clientHeight * quality)
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; gl.viewport(0, 0, w, h) }
  }
  return {
    draw(time, { focus, day, zoom, shade, px }) {
      // Drop the resolution on machines that cannot keep up.
      if (time - last > .028 && time - last < .2) { if (++slow > 40 && quality > .6) { quality *= .75; slow = 0 } } else if (slow) slow--
      last = time
      resize()
      gl.uniform2f(at.R, canvas.width, canvas.height); gl.uniform2f(at.P, px, 0)
      gl.uniform1f(at.T, time); gl.uniform1f(at.F, focus); gl.uniform1f(at.D, day); gl.uniform1f(at.Z, zoom); gl.uniform1f(at.S, shade)
      gl.drawArrays(gl.TRIANGLES, 0, 3)
    }
  }
})()
