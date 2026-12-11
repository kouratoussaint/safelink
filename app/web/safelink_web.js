// SafeLink Web (ADR 0042, lot W3) : choix d'un fichier, lecture du texte
// d'une photo (tesseract.js) et des QR codes (zxing-wasm), dans le
// navigateur. Rien n'est envoyé : les bibliothèques sont servies par le
// site (dossiers ocr/ et qr/, tools/web/bibliotheques.py) et chargées
// seulement à la première photo.
(function () {
  'use strict';

  const loaded = {};
  function loadScript(path) {
    if (!loaded[path]) {
      loaded[path] = new Promise(function (resolve, reject) {
        const script = document.createElement('script');
        script.src = new URL(path, document.baseURI).href;
        script.onload = resolve;
        script.onerror = function () {
          delete loaded[path];
          reject(new Error('chargement impossible'));
        };
        document.head.appendChild(script);
      });
    }
    return loaded[path];
  }

  // Choix d'un fichier (photo, document). `camera` : ouvre directement
  // l'appareil photo sur un téléphone. Résout `null` si rien n'est choisi.
  window.safelinkPickFile = function (accept, camera) {
    return new Promise(function (resolve) {
      const input = document.createElement('input');
      input.type = 'file';
      input.accept = accept;
      if (camera) input.setAttribute('capture', 'environment');
      input.style.display = 'none';
      let done = false;
      function finish(value) {
        if (done) return;
        done = true;
        input.remove();
        resolve(value);
      }
      input.addEventListener('change', function () {
        const file = input.files && input.files[0];
        if (!file) return finish(null);
        file.arrayBuffer().then(
          function (buffer) {
            finish({ name: file.name, type: file.type, bytes: new Uint8Array(buffer) });
          },
          function () { finish(null); },
        );
      });
      input.addEventListener('cancel', function () { finish(null); });
      document.body.appendChild(input);
      input.click();
    });
  };

  // Lecture du texte : mêmes réglages que l'appli Android (modèle français
  // tessdata_fast, images réduites au-delà de 3 200 px).
  let worker = null;
  function ocrWorker() {
    if (!worker) {
      worker = loadScript('ocr/tesseract.min.js').then(function () {
        const base = new URL('ocr/', document.baseURI).href;
        return window.Tesseract.createWorker('fra', 1, {
          workerPath: base + 'worker.min.js',
          corePath: base + 'core',
          langPath: base + 'lang',
          gzip: true,
          workerBlobURL: false,
        }).then(async function (w) {
          // Découpage automatique de la page, comme sur Android
          // (PSM_AUTO) : bulles et colonnes d'une capture.
          await w.setParameters({ tessedit_pageseg_mode: '3' });
          return w;
        });
      });
      worker.catch(function () { worker = null; });
    }
    return worker;
  }

  async function prepare(bytes) {
    const blob = new Blob([bytes]);
    const bitmap = await createImageBitmap(blob);
    const largest = Math.max(bitmap.width, bitmap.height);
    // Grandes images réduites (comme sur Android) ; petites images
    // agrandies : Tesseract lit mal les caractères de moins de 20 pixels.
    let scale = 1;
    if (largest > 3200) scale = 3200 / largest;
    else if (largest < 1600) scale = Math.min(3, 1600 / largest);
    if (scale === 1) {
      return { image: blob, width: bitmap.width, height: bitmap.height };
    }
    const width = Math.round(bitmap.width * scale);
    const height = Math.round(bitmap.height * scale);
    const canvas = document.createElement('canvas');
    canvas.width = width;
    canvas.height = height;
    const context = canvas.getContext('2d');
    context.imageSmoothingQuality = 'high';
    context.drawImage(bitmap, 0, 0, width, height);
    const resized = await new Promise(function (r) { canvas.toBlob(r, 'image/png'); });
    return { image: resized, width: width, height: height };
  }

  window.safelinkReadImage = async function (bytes) {
    let prepared;
    try {
      prepared = await prepare(bytes);
    } catch (e) {
      return { status: 'unreadable' };
    }
    const ocr = await ocrWorker();
    const result = await ocr.recognize(prepared.image, {}, { text: true, blocks: true });
    const data = result.data;
    const words = [];
    let line = 0;
    (data.blocks || []).forEach(function (block) {
      (block.paragraphs || []).forEach(function (paragraph) {
        (paragraph.lines || []).forEach(function (row) {
          (row.words || []).forEach(function (word) {
            const box = word.bbox;
            words.push({
              text: word.text,
              line: line,
              l: Math.round(box.x0),
              t: Math.round(box.y0),
              r: Math.round(box.x1),
              b: Math.round(box.y1),
              c: Math.round(word.confidence),
            });
          });
          line++;
        });
      });
    });
    return {
      status: 'ok',
      text: data.text || '',
      confidence: Math.round(data.confidence || 0),
      width: prepared.width,
      height: prepared.height,
      words: words,
    };
  };

  // QR code d'une image : zxing-cpp compilé en WebAssembly.
  let zxing = null;
  function qrReader() {
    if (!zxing) {
      zxing = loadScript('qr/zxing-reader.js').then(function () {
        const base = new URL('qr/', document.baseURI).href;
        window.ZXingWASM.prepareZXingModule({
          overrides: {
            locateFile: function (path, prefix) {
              return path.endsWith('.wasm') ? base + path : prefix + path;
            },
          },
          fireImmediately: true,
        });
        return window.ZXingWASM;
      });
      zxing.catch(function () { zxing = null; });
    }
    return zxing;
  }

  window.safelinkReadQr = async function (bytes) {
    const reader = await qrReader();
    const results = await reader.readBarcodes(new Blob([bytes]), {
      formats: ['QRCode'],
      tryHarder: true,
      maxNumberOfSymbols: 1,
    });
    const first = results.find(function (r) { return r.isValid; });
    return first ? first.text : null;
  };
})();
