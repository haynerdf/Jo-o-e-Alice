// Aba Categorias: nome, categoria-mãe (submenu), ordem no menu, criar e excluir.
import * as db from "./client.js";
import { $, $$, esc, toast, busy, enc, dialog, field, slug, num } from "./ui.js";

let cats = [], counts = {}, pane;
const dlg = dialog("cDlg");

export async function render(el) {
  pane = el;
  pane.innerHTML = '<p class="muted">Carregando categorias…</p>';
  const [c, prods] = await Promise.all([db.select("categories", "select=*&order=order.asc"), db.select("products", "select=cat")]);
  cats = c; counts = {};
  for (const p of prods) if (p.cat) counts[p.cat] = (counts[p.cat] ?? 0) + 1;
  draw();
}

const parentName = (c) => cats.find((x) => x.id === c.parent)?.name.trim();

function draw() {
  pane.innerHTML = `<h2>Categorias</h2>
    <p class="hint">Categorias sem “mãe” aparecem no menu principal; as que têm mãe viram submenu.</p>
    <div class="tools"><button class="btn" id="cNew">＋ Nova categoria</button></div>
    ${cats.map((c) => `<div class="item"><div class="txt"><b>${esc(c.name.trim())}</b>
      <small>${c.parent ? "Submenu de " + esc(parentName(c) || "?") : "Menu principal"} · ordem ${c.order} · ${counts[c.id] ?? 0} produto(s)${c.pickup_only ? " · só retirada" : ""}</small></div>
      <div class="go"><button class="btn sm alt" data-edit="${esc(c.id)}">Editar</button></div></div>`).join("") || '<p class="muted">Nenhuma categoria.</p>'}`;
  $("#cNew", pane).onclick = () => open(null);
  $$("[data-edit]", pane).forEach((b) => (b.onclick = () => open(cats.find((c) => c.id === b.dataset.edit))));
}

function open(c) {
  const n = !c;
  c = c ?? { name: "", parent: "", order: (Math.max(0, ...cats.map((x) => x.order)) || 0) + 1, emoji: "" };
  dlg.innerHTML = `<h3>${n ? "Nova categoria" : "Editar categoria"}</h3>
  <form id="cForm" class="form" novalidate>
    ${field("Nome", "name", c.name.trim(), "w required")}
    <label class="f">Dentro de<select name="parent"><option value="">— Menu principal —</option>${cats.filter((x) => x.id !== c.id && !x.parent).map((x) => `<option value="${esc(x.id)}"${x.id === c.parent ? " selected" : ""}>${esc(x.name.trim())}</option>`).join("")}</select></label>
    <label class="chk w"><input type="checkbox" name="pickup_only"${c.pickup_only ? " checked" : ""}>Apenas retirada na loja (ex.: Móveis): todos os produtos desta categoria não enviam por frete</label>
    ${field("Ordem no menu", "order", c.order, 'inputmode="numeric"', "<small>Menor número aparece primeiro.</small>")}
    <p class="formerr w" id="cErr" role="alert" hidden></p>
    <div class="row w">${n ? "" : '<button class="btn ghost" type="button" id="cDel" style="color:#b4233f">Excluir</button>'}<button class="btn ghost" type="button" id="cCancel">Cancelar</button><button class="btn" type="submit" id="cSave">Salvar</button></div>
  </form>`;
  const err = (m) => { const e = $("#cErr", dlg); e.textContent = m; e.hidden = !m; };
  $("#cCancel", dlg).onclick = () => dlg.close();
  $("#cDel", dlg)?.addEventListener("click", async (e) => {
    if (counts[c.id]) return err(`Mova os ${counts[c.id]} produto(s) para outra categoria antes de excluir.`);
    if (!confirm(`Excluir a categoria "${c.name.trim()}"?`)) return;
    await busy(e.target, "Excluindo…", async () => { await db.remove("categories", `id=eq.${enc(c.id)}`); dlg.close(); await render(pane); toast("Categoria excluída."); });
  });
  $("#cForm", dlg).onsubmit = async (e) => {
    e.preventDefault();
    const f = e.target.elements;
    const row = { name: f.name.value.trim().toUpperCase(), parent: f.parent.value || null, order: Math.round(num(f.order.value)), pickup_only: f.pickup_only.checked };
    if (row.name.length < 2) return err("Informe o nome.");
    if (!Number.isFinite(row.order)) return err("Ordem inválida (use um número).");
    err("");
    await busy($("#cSave", dlg), "Salvando…", async () => {
      if (n) await db.insert("categories", { id: `${slug(row.name)}-${Math.random().toString(36).slice(2, 6)}`, ...row });
      else await db.update("categories", `id=eq.${enc(c.id)}`, row);
      dlg.close(); await render(pane); toast("Categoria salva.");
    });
  };
  dlg.showModal();
}
