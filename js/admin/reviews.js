// Aba Avaliações: aprovar (aparece na loja) ou excluir. As novas chegam como "pendentes".
import * as db from "./client.js";
import { $, $$, esc, toast, busy, when, enc } from "./ui.js";

let rows = [], names = new Map(), pane, only = "pendentes";

export async function render(el) {
  pane = el;
  pane.innerHTML = '<p class="muted">Carregando avaliações…</p>';
  const [rv, pr] = await Promise.all([
    db.select("reviews", "select=id,product_id,nome,rating,comment,approved,created_at&order=created_at.desc&limit=300"),
    db.select("products", "select=id,name"),
  ]);
  rows = rv; names = new Map(pr.map((p) => [p.id, p.name]));
  draw();
}

const stars = (n) => "★".repeat(n) + "☆".repeat(5 - n);

function draw() {
  const pend = rows.filter((r) => !r.approved), appr = rows.filter((r) => r.approved);
  const list = only === "pendentes" ? pend : only === "aprovadas" ? appr : rows;
  pane.innerHTML = `<h2>Avaliações <span class="count">${pend.length ? pend.length + " para aprovar" : ""}</span></h2>
    <div class="chips" role="group" aria-label="Filtrar">
      <button data-f="pendentes" aria-pressed="${only === "pendentes"}">Para aprovar (${pend.length})</button>
      <button data-f="aprovadas" aria-pressed="${only === "aprovadas"}">Publicadas (${appr.length})</button>
      <button data-f="todas" aria-pressed="${only === "todas"}">Todas (${rows.length})</button></div>
    ${list.map((r) => `<div class="card"><div style="display:flex;gap:10px;align-items:center;flex-wrap:wrap">
        <span style="color:#f5a623;letter-spacing:1px" aria-label="${r.rating} de 5">${stars(r.rating)}</span><b>${esc(r.nome)}</b>
        <span class="tag${r.approved ? " ok" : ""}">${r.approved ? "Publicada" : "Para aprovar"}</span><small class="muted">${when(r.created_at)}</small></div>
      <div><small class="muted">${esc(names.get(r.product_id) || r.product_id)}</small></div>
      ${r.comment ? `<p style="margin:6px 0">${esc(r.comment)}</p>` : ""}
      <div class="tools" style="margin:8px 0 0">${r.approved ? `<button class="btn sm ghost" data-un="${r.id}">Ocultar</button>` : `<button class="btn sm" data-ok="${r.id}">Aprovar</button>`}<button class="btn sm ghost" data-del="${r.id}" style="color:#b4233f">Excluir</button></div></div>`).join("") || '<p class="muted">Nenhuma avaliação aqui.</p>'}`;
  $$("[data-f]", pane).forEach((b) => (b.onclick = () => { only = b.dataset.f; draw(); }));
  const set = (id, approved) => async (e) => busy(e.target, "…", async () => {
    await db.update("reviews", `id=eq.${enc(id)}`, { approved });
    rows.find((r) => r.id === id).approved = approved; toast(approved ? "Avaliação publicada." : "Avaliação ocultada."); draw();
  });
  $$("[data-ok]", pane).forEach((b) => (b.onclick = set(b.dataset.ok, true)));
  $$("[data-un]", pane).forEach((b) => (b.onclick = set(b.dataset.un, false)));
  $$("[data-del]", pane).forEach((b) => (b.onclick = async (e) => {
    if (!confirm("Excluir esta avaliação?")) return;
    await busy(e.target, "…", async () => { await db.remove("reviews", `id=eq.${enc(b.dataset.del)}`); rows = rows.filter((r) => r.id !== b.dataset.del); toast("Avaliação excluída."); draw(); });
  }));
}
