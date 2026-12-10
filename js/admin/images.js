// Prepara a foto no próprio navegador: JPG principal + WebP de 900 e 480 px (iguais às que a vitrine usa).
const MAX_SIDE = 1000;

async function load(file) {
  try { return await createImageBitmap(file, { imageOrientation: "from-image" }); }
  catch {
    return new Promise((ok, fail) => {
      const url = URL.createObjectURL(file), img = new Image();
      img.onload = () => { URL.revokeObjectURL(url); ok(img); };
      img.onerror = () => { URL.revokeObjectURL(url); fail(new Error("Não consegui abrir essa foto.")); };
      img.src = url;
    });
  }
}
const blobOf = (canvas, type, q) => new Promise((ok) => canvas.toBlob(ok, type, q));

function draw(img, w, h) {
  const c = document.createElement("canvas");
  c.width = w; c.height = h;
  const g = c.getContext("2d");
  g.fillStyle = "#fff"; g.fillRect(0, 0, w, h);           // PNG com fundo transparente vira fundo branco
  g.drawImage(img, 0, 0, w, h);
  return c;
}

export async function processImage(file) {
  if (!/^image\/(jpeg|png|webp)$/.test(file.type)) throw new Error("Use uma foto JPG, PNG ou WEBP.");
  if (file.size > 12 * 1024 * 1024) throw new Error("Foto muito grande (máximo 12 MB).");
  const img = await load(file);
  const w0 = img.width, h0 = img.height;
  if (!w0 || !h0) throw new Error("Não consegui abrir essa foto.");
  const k = Math.min(1, MAX_SIDE / Math.max(w0, h0));
  const jpg = await blobOf(draw(img, Math.round(w0 * k), Math.round(h0 * k)), "image/jpeg", 0.85);
  const webp = {};
  for (const w of [900, 480]) {
    const ww = Math.min(w, w0);
    const b = await blobOf(draw(img, ww, Math.round(h0 * ww / w0)), "image/webp", 0.78);
    if (b?.type === "image/webp") webp[w] = b;
  }
  return { jpg, webp900: webp[900] ?? null, webp480: webp[480] ?? null };
}

/** Foto do vendedor: recorte quadrado central, 320 px, JPG. */
export async function processAvatar(file) {
  if (!/^image\/(jpeg|png|webp)$/.test(file.type)) throw new Error("Use uma foto JPG, PNG ou WEBP.");
  if (file.size > 12 * 1024 * 1024) throw new Error("Foto muito grande (máximo 12 MB).");
  const img = await load(file);
  const side = Math.min(img.width, img.height);
  if (!side) throw new Error("Não consegui abrir essa foto.");
  const c = document.createElement("canvas");
  c.width = c.height = 320;
  const g = c.getContext("2d");
  g.fillStyle = "#fff"; g.fillRect(0, 0, 320, 320);
  g.drawImage(img, (img.width - side) / 2, (img.height - side) / 2, side, side, 0, 0, 320, 320);
  return blobOf(c, "image/jpeg", 0.85);
}
