// Abas Loja (textos, contato, endereço) e Frete (origem, grátis, entrega local).
import * as db from "./client.js";
import { $, esc, toast, busy, num, field } from "./ui.js";
import { digits, validCEP, maskCEP } from "../utils.js";
import { processAvatar, processImage } from "./images.js";

const inputs = (o) => o; // (reservado para validações futuras)
const seller = (n, title, s) => {
  const k = n === 1 ? "whats" : "whats2", photo = s[k + "_photo"] || "";
  return `<fieldset class="w sel" style="border:1px solid var(--line);border-radius:12px;padding:12px;display:grid;gap:10px"><legend>${title}</legend>
    <div style="display:flex;gap:12px;align-items:center"><img id="sImg${n}" alt="" ${photo ? `src="${esc(photo)}"` : "hidden"} style="width:64px;height:64px;border-radius:50%;object-fit:cover;background:#eee"><label class="f" style="flex:1">Foto do vendedor<input type="file" id="sFile${n}" accept="image/jpeg,image/png,image/webp"></label></div>
    ${photo ? `<label class="chk"><input type="checkbox" name="${k}_nophoto">Remover a foto</label>` : ""}
    ${field("Nome do vendedor", k + "_name", s[k + "_name"], "", "<small>Aparece para o cliente escolher. Ex.: Ana</small>")}
    ${field("WhatsApp (com DDD)", k, s[k], 'inputmode="numeric"', "<small>Só números. Ex.: 5563999341818. " + (n === 2 ? "Deixe vazio para não mostrar." : "") + "</small>")}
  </fieldset>`;
};
const msg = (pane, text) => { const e = $(".formerr", pane); e.textContent = text; e.hidden = !text; };

// ---------- Loja ----------
export async function renderStore(el) {
  el.innerHTML = '<p class="muted">Carregando…</p>';
  const [s] = await db.select("settings", "id=eq.1&select=*");
  el.innerHTML = `<h2>Dados da loja</h2><div class="card"><form class="form" id="sForm" novalidate>
    ${field("Nome da loja", "name", s.name, "w")}
    ${field("Aviso no topo do site", "notice", s.notice, "w", "<small>Ex.: Frete grátis em compras acima de R$ 200,00. Deixe vazio para esconder.</small>")}
    ${field("Título principal", "banner_title", s.banner_title, "w")}
    <label class="f w">Texto abaixo do título<textarea name="banner_text">${esc(s.banner_text)}</textarea></label>
    ${seller(1, "Vendedor 1 (WhatsApp principal)", s)}
    ${seller(2, "Vendedor 2 (opcional)", s)}
    ${field("Instagram", "instagram", s.instagram, "", "<small>Ex.: @joaoealicekids</small>")}
    ${field("YouTube", "youtube", s.youtube || "", "", "<small>Link do canal (https://youtube.com/@…) ou @canal. Vazio = não mostra.</small>")}
    <label class="f w">Guia de medidas (aparece nos produtos com tamanho)<textarea name="size_guide" rows="8" placeholder="Tam | Idade | Altura&#10;P | 3 a 6 meses | 56 a 64 cm">${esc(s.size_guide)}</textarea>
      <small>Uma linha por tamanho, colunas separadas por | . A 1ª linha é o título. Deixe vazio para não mostrar o guia. <button type="button" class="linkbtn" id="sGuideEx">Usar modelo de exemplo</button> (confira as medidas com a sua tabela de fornecedor antes de salvar).</small></label>
    ${field("Horário de atendimento", "hours", s.hours, "w")}
    ${field("Endereço", "address", s.address, "w")}
    <fieldset class="w" style="border:1px solid var(--line);border-radius:12px;padding:12px;display:grid;gap:10px"><legend>Foto da loja (aparece junto do endereço)</legend>
      <img id="sStoreImg" alt="" ${s.store_photo ? `src="${esc(s.store_photo)}"` : "hidden"} style="width:100%;max-width:320px;aspect-ratio:16/10;object-fit:cover;border-radius:12px;background:#eee">
      <label class="f">Foto da fachada ou do interior<input type="file" id="sStoreFile" accept="image/jpeg,image/png,image/webp"></label>
      ${s.store_photo ? '<label class="chk"><input type="checkbox" name="store_nophoto">Remover a foto</label>' : ""}
    </fieldset>
    ${field("Link do mapa (Google Maps)", "maps_url", s.maps_url, "w")}
    <p class="formerr w" role="alert" hidden></p>
    <div class="row w"><button class="btn" type="submit" id="sSave">Salvar</button></div></form></div>`;
  const avatars = {};
  for (const n of [1, 2]) $(`#sFile${n}`, el).onchange = async (e) => {
    const f = e.target.files[0]; if (!f) return;
    try { msg(el, ""); avatars[n] = await processAvatar(f); const im = $(`#sImg${n}`, el); im.src = URL.createObjectURL(avatars[n]); im.hidden = false; }
    catch (x) { delete avatars[n]; e.target.value = ""; msg(el, x.message); }
  };
  $("#sGuideEx", el).onclick = () => {
    const ta = $("#sForm [name=size_guide]", el);
    if (ta.value.trim() && !confirm("Substituir o guia atual pelo modelo de exemplo?")) return;
    ta.value = "Tam | Idade | Altura (cm) | Peito (cm) | Cintura (cm)\nP | 3 a 6 meses | 56 a 64 | 41 | 40\nM | 6 a 9 meses | 64 a 70 | 43 | 42\nG | 9 a 12 meses | 70 a 76 | 45 | 44\n1 | 1 ano | 76 a 82 | 47 | 46\n2 | 2 anos | 82 a 90 | 50 | 48\n3 | 3 anos | 90 a 97 | 52 | 50\n4 | 4 anos | 97 a 104 | 54 | 51";
  };
  let storeImg = null;
  $("#sStoreFile", el).onchange = async (e) => {
    const f = e.target.files[0]; if (!f) return;
    try { msg(el, ""); storeImg = await processImage(f); const im = $("#sStoreImg", el); im.src = URL.createObjectURL(storeImg.jpg); im.hidden = false; }
    catch (x) { storeImg = null; e.target.value = ""; msg(el, x.message); }
  };
  $("#sForm", el).onsubmit = async (e) => {
    e.preventDefault();
    const f = e.target.elements;
    const row = Object.fromEntries(["name", "notice", "banner_title", "banner_text", "whats", "whats2", "whats_name", "whats2_name", "size_guide", "instagram", "youtube", "hours", "address", "maps_url"].map((k) => [k, f[k].value.trim()]));
    row.whats = digits(row.whats);
    row.whats2 = digits(row.whats2);
    if (row.whats2 && !/^\d{12,13}$/.test(row.whats2)) return msg(el, "2º WhatsApp inválido. Use 55 + DDD + número (12 ou 13 dígitos).");
    if (!row.name) return msg(el, "Informe o nome da loja.");
    if (row.whats && !/^\d{12,13}$/.test(row.whats)) return msg(el, "WhatsApp inválido. Use 55 + DDD + número (12 ou 13 dígitos).");
    if (row.maps_url && !/^https:\/\//.test(row.maps_url)) return msg(el, "O link do mapa precisa começar com https://");
    msg(el, "");
    await busy($("#sSave", el), "Salvando…", async () => {
      for (const n of [1, 2]) {
        const k = n === 1 ? "whats" : "whats2";
        if (avatars[n]) { const path = `vendedores/v${n}-${Date.now()}.jpg`; await db.upload(path, avatars[n]); row[k + "_photo"] = db.publicUrl(path); }
        else if (f[k + "_nophoto"]?.checked) row[k + "_photo"] = "";
      }
      if (storeImg) {
        const base = `loja/loja-${Date.now()}`;
        await db.upload(`${base}.jpg`, storeImg.jpg);
        if (storeImg.webp900) await db.upload(`${base}-900.webp`, storeImg.webp900);
        row.store_photo = db.publicUrl(`${base}.jpg`);
      } else if (f.store_nophoto?.checked) row.store_photo = "";
      await db.update("settings", "id=eq.1", { ...row, updated_at: new Date().toISOString() }); toast("Dados da loja salvos."); renderStore(el); });
  };
}

// ---------- Frete ----------
const APPLIES = [["motoboy", "Entrega local (motoboy)"], ["entrega_local", "Entrega local (carro)"], ["pac", "Correios PAC"], ["sedex", "Correios SEDEX"]];

export async function renderShipping(el) {
  el.innerHTML = '<p class="muted">Carregando…</p>';
  const [c] = await db.select("shipping_config", "id=eq.1&select=*");
  const ranges = (c.local_free_ceps ?? []).map(([a, b]) => `${a}-${b}`).join("\n");
  const br = (n) => String(n).replace(".", ",");
  el.innerHTML = `<h2>Frete</h2><div class="card"><form class="form" id="fForm" novalidate>
    ${field("CEP de origem (de onde você envia)", "origin_cep", maskCEP(c.origin_cep), 'inputmode="numeric" maxlength="9"', "<small>Use o CEP do endereço cadastrado no Melhor Envio.</small>")}
    ${field("Frete grátis a partir de (R$)", "free_min", br(c.free_min), 'inputmode="decimal"')}
    ${field("Cidade da loja", "local_city", c.local_city)}
    ${field("UF", "local_uf", c.local_uf, 'maxlength="2"')}
    ${field("Motoboy (R$)", "motoboy_price", br(c.motoboy_price), 'inputmode="decimal"')}
    ${field("Entrega de carro (R$)", "car_price", br(c.car_price), 'inputmode="decimal"')}
    ${field("Prazo da entrega local (dias)", "local_days", c.local_days, 'inputmode="numeric"')}
    ${field("Dias para separar o pedido", "handling_days", c.handling_days, 'inputmode="numeric"')}
    <fieldset class="w"><legend>O frete grátis vale para</legend>${APPLIES.map(([k, l]) => `<label class="chk"><input type="checkbox" name="ap_${k}"${(c.free_applies ?? []).includes(k) ? " checked" : ""}>${l}</label>`).join("")}</fieldset>
    <label class="f w">Frete grátis para estes CEPs (entrega local)<textarea name="ranges" placeholder="77000000-77099999">${esc(ranges)}</textarea><small>Um intervalo por linha, só números: início-fim.</small></label>
    <label class="chk w"><input type="checkbox" name="pickup_enabled"${c.pickup_enabled ? " checked" : ""}>Oferecer “Retirar na loja” (R$ 0,00)</label>
    <p class="formerr w" role="alert" hidden></p>
    <div class="row w"><button class="btn" type="submit" id="fSave">Salvar</button></div></form></div>`;
  $("#fForm", el).onsubmit = async (e) => {
    e.preventDefault();
    const f = e.target.elements;
    const money0 = (k) => num(f[k].value);
    const row = {
      origin_cep: digits(f.origin_cep.value), free_min: money0("free_min"), local_city: f.local_city.value.trim(), local_uf: f.local_uf.value.trim().toUpperCase(),
      motoboy_price: money0("motoboy_price"), car_price: money0("car_price"), local_days: Math.round(num(f.local_days.value)), handling_days: Math.round(num(f.handling_days.value)),
      free_applies: APPLIES.map(([k]) => k).filter((k) => f[`ap_${k}`].checked), pickup_enabled: f.pickup_enabled.checked, updated_at: new Date().toISOString(),
    };
    if (!validCEP(row.origin_cep)) return msg(el, "CEP de origem inválido.");
    for (const k of ["free_min", "motoboy_price", "car_price"]) if (!(row[k] >= 0)) return msg(el, "Confira os valores em reais (use números, ex.: 10,00).");
    for (const k of ["local_days", "handling_days"]) if (!(row[k] >= 0 && row[k] <= 60)) return msg(el, "Os prazos devem ser números de 0 a 60.");
    if (!row.local_city || !/^[A-Z]{2}$/.test(row.local_uf)) return msg(el, "Informe a cidade e a UF (2 letras) da loja.");
    const lines = f.ranges.value.split("\n").map((l) => l.trim()).filter(Boolean);
    const parsed = lines.map((l) => l.replace(/\D+/g, " ").trim().split(" "));
    if (parsed.some((p) => p.length !== 2 || p.some((x) => x.length !== 8) || Number(p[0]) > Number(p[1]))) return msg(el, "Intervalos de CEP inválidos. Use o formato 77000000-77099999, um por linha.");
    row.local_free_ceps = parsed;
    msg(el, "");
    await busy($("#fSave", el), "Salvando…", async () => { await db.update("shipping_config", "id=eq.1", inputs(row)); toast("Frete salvo."); });
  };
}
