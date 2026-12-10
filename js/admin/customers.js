// Aba Clientes: lista com busca; o CPF só aparece completo quando o administrador pede (nota fiscal).
import * as db from "./client.js";
import { $, $$, esc, toast, busy, when } from "./ui.js";
import { digits, maskCEP, maskCPF } from "../utils.js";

let rows = [], q = "", pane;

export async function render(el) {
  pane = el;
  pane.innerHTML = '<p class="muted">Carregando clientes…</p>';
  rows = await db.select("customers", "select=id,nome,email,whatsapp,cep,endereco,numero,complemento,bairro,cidade,uf,cpf_mask,created_at&order=created_at.desc&limit=500");
  draw();
}

function draw() {
  const t = q.trim().toLowerCase();
  const list = rows.filter((c) => !t || `${c.nome} ${c.email} ${c.whatsapp} ${c.cidade}`.toLowerCase().includes(t));
  pane.innerHTML = `<h2>Clientes <span class="count">${rows.length}</span></h2>
    <div class="tools"><input type="search" id="cq" placeholder="Buscar por nome, e-mail, telefone ou cidade" value="${esc(q)}" aria-label="Buscar cliente"></div>
    ${list.map((c) => { const wa = digits(c.whatsapp); return `<div class="card"><b>${esc(c.nome)}</b> <small class="muted">desde ${when(c.created_at)}</small>
      <dl class="kv"><dt>WhatsApp</dt><dd><a href="https://wa.me/${wa.length <= 11 ? "55" + wa : wa}" target="_blank" rel="noopener">${esc(c.whatsapp)}</a></dd>
        <dt>E-mail</dt><dd>${esc(c.email)}</dd>
        <dt>Endereço</dt><dd>${esc(c.endereco)}, ${esc(c.numero)}${c.complemento ? " (" + esc(c.complemento) + ")" : ""} – ${esc(c.bairro)}, ${esc(c.cidade)}/${esc(c.uf)} – ${esc(maskCEP(c.cep))}</dd>
        <dt>CPF</dt><dd><span data-cpf="${c.id}">${esc(c.cpf_mask)}</span> <button class="btn sm ghost" data-show="${c.id}">Mostrar CPF</button></dd></dl></div>`; }).join("") || '<p class="muted">Nenhum cliente por aqui.</p>'}`;
  $("#cq", pane).oninput = (e) => { q = e.target.value; const pos = e.target.selectionStart; draw(); const i = $("#cq", pane); i.focus(); i.setSelectionRange(pos, pos); };
  $$("[data-show]", pane).forEach((b) => (b.onclick = () => busy(b, "…", async () => {
    const cpf = await db.rpc("admin_customer_cpf", { p_id: b.dataset.show });
    $(`[data-cpf="${b.dataset.show}"]`, pane).textContent = maskCPF(cpf || "");
    b.remove();
  })));
}
