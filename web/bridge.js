// Browser services for lib/data/platform/platform_web.dart.
(() => {
  'use strict';
  const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
  let listening = null; // The recogniser in use.
  let stopped = false; // The person tapped stop.
  let stopSensor = () => {};

  // Quarter turns of the screen from the phone's upright position.
  const screenAngle = () => {
    const a = typeof window.orientation === 'number'
      ? window.orientation
      : (screen.orientation && screen.orientation.angle) || 0;
    return (a + 360) % 360;
  };

  const ask = async () => {
    const answers = [];
    for (const kind of [window.DeviceOrientationEvent]) {
      if (kind && kind.requestPermission) answers.push(await kind.requestPermission());
    }
    return answers.every((a) => a === 'granted');
  };

  window.omni = {
    read(key) {
      try { return localStorage.getItem(key); } catch (_) { return null; }
    },
    write(key, value) {
      // Full or blocked storage must not break calculating.
      try { localStorage.setItem(key, value); } catch (_) {}
    },
    remove(key) {
      try { localStorage.removeItem(key); } catch (_) {}
    },

    async file(path) {
      const reply = await fetch(path);
      if (!reply.ok) throw new Error(path);
      return reply.arrayBuffer();
    },

    get canShare() { return !!navigator.share; },
    async share(text) {
      try {
        await navigator.share({ text });
        return true;
      } catch (e) {
        return e.name === 'AbortError'; // Closing the sheet is not a failure.
      }
    },

    get canListen() { return !!Recognition; },
    listen(onRecorded) {
      return new Promise((resolve) => {
        const r = new Recognition();
        let words = [];
        let problem = 'not_heard';
        r.lang = /^en\b/.test(navigator.language) ? navigator.language : 'en-IN';
        r.maxAlternatives = 5;
        r.interimResults = false;
        r.continuous = false;
        const done = () => {
          clearTimeout(limit);
          if (listening !== r) return;
          listening = null;
          resolve(words.length ? ['', ...words] : [stopped ? 'cancelled' : problem]);
        };
        r.onresult = (e) => {
          const last = e.results[e.results.length - 1];
          words = Array.from(last, (a) => a.transcript.trim()).filter(Boolean);
          r.stop();
        };
        r.onspeechend = () => onRecorded();
        r.onerror = (e) => {
          problem = {
            'not-allowed': 'no_permission',
            'audio-capture': 'no_microphone',
            'no-speech': 'not_heard',
            'aborted': 'cancelled',
          }[e.error] || 'unavailable';
        };
        r.onend = done;
        stopped = false;
        listening = r;
        // Safari sometimes never reports the end.
        const limit = setTimeout(() => { try { r.abort(); } catch (_) {} done(); }, 15000);
        try {
          r.start();
        } catch (_) {
          problem = 'unavailable';
          done();
        }
      });
    },
    stopListening() {
      if (!listening) return;
      stopped = true;
      const r = listening;
      r.stop(); // Words already said are still delivered.
      setTimeout(() => { if (listening === r) r.abort(); }, 3000);
    },

    get motionNeedsTap() {
      return !!(window.DeviceOrientationEvent && DeviceOrientationEvent.requestPermission);
    },
    allowMotion() {
      if (!this.motionNeedsTap) return Promise.resolve(true);
      // Safari only shows its question during a tap. Flutter may call this just
      // before the browser counts the tap, so the click that follows tries again.
      return new Promise((resolve) => {
        let settled = false;
        const finish = (v) => {
          if (settled) return;
          settled = true;
          document.removeEventListener('click', again, true);
          document.removeEventListener('touchend', again, true);
          resolve(v);
        };
        const again = () => ask().then(finish, () => {});
        document.addEventListener('click', again, true);
        document.addEventListener('touchend', again, true);
        ask().then(finish, () => {});
        setTimeout(() => finish(false), 60000);
      });
    },
    startMotion(sensor, onReading, onMissing) {
      stopSensor();
      const compass = sensor === 'compass';
      // Chrome reports true directions in a separate event.
      const name = compass && 'ondeviceorientationabsolute' in window
        ? 'deviceorientationabsolute' : 'deviceorientation';
      let any = false;
      const read = (e) => {
        const angle = screenAngle();
        if (compass) {
          const safari = typeof e.webkitCompassHeading === 'number';
          if (!safari && (e.alpha === null || !e.absolute)) return;
          any = true;
          const heading = safari ? e.webkitCompassHeading : 360 - e.alpha;
          const off = safari ? e.webkitCompassAccuracy : 0;
          onReading([(heading + angle + 360) % 360, off < 0 || off > 20 ? 1 : 3]);
          return;
        }
        if (e.beta === null || e.gamma === null) return;
        any = true;
        const b = e.beta * Math.PI / 180;
        const g = e.gamma * Math.PI / 180;
        // Which way is up, along the phone's right, top and front.
        const x = -Math.cos(b) * Math.sin(g);
        const y = Math.sin(b);
        const z = Math.cos(b) * Math.cos(g);
        const [right, top] = { 90: [-y, x], 180: [-x, -y], 270: [y, -x] }[angle] || [x, y];
        onReading([right * 9.81, top * 9.81, z * 9.81]);
      };
      window.addEventListener(name, read);
      const wait = setTimeout(() => { if (!any) onMissing(); }, 3000);
      stopSensor = () => {
        clearTimeout(wait);
        window.removeEventListener(name, read);
        stopSensor = () => {};
      };
    },
    stopMotion() { stopSensor(); },
  };
})();
