// Utilidades de tela do painel.
import { esc } from "../utils.js";
export { esc };

export const $ = (sel, root = document) => root.querySelector(sel);
export const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];

let timer;
export function toast(msg, isErr = false) {
  const t = $("#toast");
  t.textContent = msg; t.className = isErr ? "err" : ""; t.hidden = false;
  clearTimeout(timer); timer = setTimeout(() => { t.hidden = true; }, isErr ? 6000 : 3000);
}

/** Desliga o botão enquanto roda a ação e mostra erros como aviso. */
export async function busy(btn, label, fn) {
  const old = btn.textContent;
  btn.disabled = true; btn.textContent = label;
  try { return await fn(); }
  catch (e) { if (e?.name === "AuthError") throw e; toast(e.message || "Algo deu errado.", true); }
  finally { btn.disabled = false; btn.textContent = old; }
}

/** "12,5" ou "12.5" → 12.5 ; vazio → NaN */
export const num = (v) => { const s = String(v ?? "").trim().replace(",", "."); return s === "" ? NaN : Number(s); };
export const when = (iso) => new Date(iso).toLocaleString("pt-BR", { dateStyle: "short", timeStyle: "short" });
export const enc = encodeURIComponent;
export const newId = (prefix) => `${prefix}${Date.now().toString(36)}${Math.random().toString(36).slice(2, 5)}`;
export const slug = (s) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 24) || "item";

/** Campo de formulário já com os estilos do site. */
export const field = (label, name, value = "", attrs = "", extra = "") =>
  `<label class="f${/\bw\b/.test(attrs) ? " w" : ""}">${esc(label)}<input name="${name}" value="${esc(value ?? "")}" ${attrs.replace(/\bw\b/, "")}>${extra}</label>`;

/** Janela de diálogo reaproveitável. */
export function dialog(id, cls = "big") {
  let d = document.getElementById(id);
  if (!d) { d = document.createElement("dialog"); d.id = id; d.className = cls; document.body.appendChild(d); }
  return d;
}
