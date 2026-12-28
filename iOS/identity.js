

(function () {
  'use strict';
  if (window.__H4YZ1N_XBOXONES__) return;
  window.__H4YZ1N_XBOXONES__ = true;

  var UA = 'Mozilla/5.0 (SMART-TV; LINUX; Tizen 10.0) AppleWebKit/537.36 (KHTML, like Gecko) 130.0.6723.116/10.0 TV Safari/537.36';
  window.__H4YZ1N_REAL_UA = navigator.userAgent;

  function def(obj, prop, val) {
    try { Object.defineProperty(obj, prop, { get: function () { return val; }, configurable: true }); } catch (e) {}
  }

  def(navigator, 'userAgent', UA);
  def(navigator, 'appVersion', UA.replace('Mozilla/', ''));
  def(navigator, 'platform', 'Linux armv7l');
  def(navigator, 'vendor', 'Google Inc.');
  def(navigator, 'maxTouchPoints', 0);

  var brands = [
    { brand: 'SamsungBrowser', version: '10.0' },
    { brand: 'Chromium', version: '130' },
    { brand: 'Not=A?Brand', version: '24' }
  ];
  def(navigator, 'userAgentData', {
    brands: brands,
    mobile: false,
    platform: 'Linux',
    getHighEntropyValues: function () {
      return Promise.resolve({
        brands: brands, mobile: false, platform: 'Linux',
        platformVersion: '10.0', architecture: 'arm', bitness: '64',
        model: 'SMART-TV', uaFullVersion: '130.0.6723.116',
        fullVersionList: brands.map(function (b) { return { brand: b.brand, version: b.version + '.0.0.0' }; })
      });
    },
    toJSON: function () { return { brands: brands, mobile: false, platform: 'Linux' }; }
  });

  // Tela de console/TV
  try {
    def(window.screen, 'width', 1920); def(window.screen, 'height', 1080);
    def(window.screen, 'availWidth', 1920); def(window.screen, 'availHeight', 1080);
    def(window.screen, 'colorDepth', 24); def(window.screen, 'pixelDepth', 24);
    def(window, 'devicePixelRatio', 1);
  } catch (e) {}


  // Hardware de TV (sem vazar iPhone)
  def(navigator, 'hardwareConcurrency', 4);
  def(navigator, 'deviceMemory', 4);
  def(navigator, 'language', 'pt-BR');
  def(navigator, 'languages', ['pt-BR', 'pt', 'en-US', 'en']);
  try { delete window.ontouchstart; } catch (e) {}

  // Ponteiro de controle remoto/mouse, sem toque
  try {
    var realMM = window.matchMedia.bind(window);
    window.matchMedia = function (q) {
      if (/pointer:\s*coarse|hover:\s*none/.test(q)) return { matches: false, media: q, addEventListener: function(){}, removeEventListener: function(){}, addListener: function(){}, removeListener: function(){} };
      if (/pointer:\s*fine|hover:\s*hover/.test(q)) return { matches: true, media: q, addEventListener: function(){}, removeEventListener: function(){}, addListener: function(){}, removeListener: function(){} };
      return realMM(q);
    };
  } catch (e) {}

  // WebGL: GPU de TV Samsung, nao Apple
  try {
    [window.WebGLRenderingContext, window.WebGL2RenderingContext].forEach(function (Ctx) {
      if (!Ctx) return;
      var orig = Ctx.prototype.getParameter;
      Ctx.prototype.getParameter = function (param) {
        if (param === 37445) return 'ARM';                 // UNMASKED_VENDOR_WEBGL
        if (param === 37446) return 'Mali-G52';            // UNMASKED_RENDERER_WEBGL
        if (param === this.VENDOR) return 'WebKit';
        if (param === this.RENDERER) return 'WebKit WebGL';
        return orig.call(this, param);
      };
    });
  } catch (e) {}

  // Telemetria coerente: troca vazamentos do aparelho real no corpo
  function fixBody(body) {
    if (typeof body !== 'string') return body;
    return body
      .replace(/Macintosh; Intel Mac OS X [^"\\]*/g, 'SMART-TV; LINUX; Tizen 10.0')
      .replace(/iPhone; CPU iPhone OS [^"\\]*/g, 'SMART-TV; LINUX; Tizen 10.0')
      .replace(/"mobileVendor":"Apple"/g, '"mobileVendor":"Samsung"')
      .replace(/"deviceType":"desktop"/g, '"deviceType":"smarttv"')
      .replace(/"deviceType":"mobile"/g, '"deviceType":"smarttv"')
      .replace(/390X844|390x844/g, '1920X1080');
  }
  try {
    var realFetch = window.fetch;
    window.fetch = function (input, init) {
      try {
        var url = typeof input === 'string' ? input : (input && input.url) || '';
        if (/browser\.events\.data\.microsoft\.com/.test(url) && init && typeof init.body === 'string') {
          init = Object.assign({}, init, { body: fixBody(init.body) });
        }
      } catch (e) {}
      return realFetch.call(this, input, init);
    };
    var realSend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.send = function (body) {
      try { if (typeof body === 'string') body = fixBody(body); } catch (e) {}
      return realSend.call(this, body);
    };
  } catch (e) {}


})();
