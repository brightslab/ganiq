{{flutter_js}}
{{flutter_build_config}}

const loading = document.getElementById('loading');
_flutter.loader.load({
  config: {
    // Everything comes from this site: nothing from Google's servers.
    canvasKitBaseUrl: 'canvaskit/',
    // The one Safari needs. tool/build_web.py leaves the others out.
    canvasKitVariant: 'full',
    fontFallbackBaseUrl: 'fonts/fallback/',
  },
  onEntrypointLoaded: async (engine) => {
    const app = await engine.initializeEngine();
    await app.runApp();
    loading.remove();
  },
}).catch(() => {
  document.getElementById('loading-text').textContent =
    'OmniCalc could not open. Check your connection and reload.';
});

// Keeps a copy on the phone, so the app opens without internet.
if ('serviceWorker' in navigator && location.hostname !== 'localhost') {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
}
