// Vendedores = números de WhatsApp da loja (até 2), cada um com nome e foto opcionais.
import { digits, esc } from "./utils.js";

export function getSellers(s = {}) {
  const mk = (n, whats, name, photo, fallback) => {
    const d = digits(whats);
    if (!d) return null;
    const p = String(photo || "").trim();
    return { id: n, whats: d, name: String(name || "").trim() || fallback, photo: p.startsWith("https://") ? p : "" };
  };
  return [mk(1, s.whats, s.whats_name, s.whats_photo, "Atendimento"), mk(2, s.whats2, s.whats2_name, s.whats2_photo, "Atendimento 2")].filter(Boolean);
}

export const fmtTel = (d) => d.replace(/^55(\d{2})(\d{4,5})(\d{4})$/, "($1) $2-$3");

/** Foto redonda do vendedor; sem foto, mostra a inicial do nome. */
export const avatar = (v, size = 44) => v.photo
  ? `<img class="av" src="${esc(v.photo)}" alt="" width="${size}" height="${size}" loading="lazy" decoding="async">`
  : `<span class="av av0" style="width:${size}px;height:${size}px" aria-hidden="true">${esc(v.name.trim().charAt(0).toUpperCase() || "•")}</span>`;
