// Camada de acesso ao back-end (Supabase REST + Edge Function). Sem dependências externas.
import { SUPABASE_URL, SUPABASE_KEY } from "./config.js";
import { digits } from "./utils.js";

const headers = {
  apikey: SUPABASE_KEY,
  Authorization: `Bearer ${SUPABASE_KEY}`,
  "Content-Type": "application/json",
};

export class ApiError extends Error {
  constructor(message, status) { super(message); this.status = status; }
}

async function request(path, { method = "GET", body, signal } = {}) {
  let res;
  try {
    res = await fetch(`${SUPABASE_URL}${path}`, { method, headers, signal, body: body ? JSON.stringify(body) : undefined });
  } catch (e) {
    if (e.name === "AbortError") throw e;
    throw new ApiError("Sem conexão. Verifique sua internet e tente de novo.", 0);
  }
  const data = await res.json().catch(() => null);
  if (!res.ok) {
    // Funções do banco devolvem a mensagem em PT-BR em "message" (ex.: "CPF inválido").
    throw new ApiError(data?.message || data?.error || "Não foi possível concluir. Tente novamente.", res.status);
  }
  return data;
}

// ---------- Catálogo ----------
export const getSettings = () =>
  request("/rest/v1/settings?id=eq.1&select=*").then((r) => r[0] ?? {});

export const getCategories = () =>
  request('/rest/v1/categories?select=id,name,emoji,order,parent&order=order.asc');

export const getProducts = () =>
  request(
    "/rest/v1/products?active=eq.true&select=id,name,ref,price,oldPrice:old_price,cat,sizes,emoji,desc,featured,soldOut:sold_out,img&order=featured.desc,name.asc",
  );

// ---------- Cliente ----------
/** Cria ou atualiza o cliente. Devolve { id, token, existing }. */
export const saveCustomer = (payload, token = null) =>
  request("/rest/v1/rpc/save_customer", { method: "POST", body: { p: payload, p_token: token } });

export const getCustomer = (token) =>
  request("/rest/v1/rpc/get_customer", { method: "POST", body: { p_token: token } });

// ---------- Pedido ----------
export const createOrder = ({ customerId, snapshot, items, shipping }) =>
  request("/rest/v1/rpc/create_order", {
    method: "POST",
    body: { p_customer: customerId, p_snapshot: snapshot, p_items: items, p_shipping: shipping },
  });

// ---------- Frete ----------
/** items: [{ id, qty }] — preço, peso e dimensões são lidos no servidor. */
export const quoteShipping = (cep, items, signal) =>
  request("/functions/v1/shipping-quote", { method: "POST", body: { cep: digits(cep), items }, signal });

// ---------- CEP (ViaCEP, com BrasilAPI como reserva) ----------
/** Retorna o endereço, null se o CEP não existe, ou lança ApiError se os serviços estiverem fora. */
export async function lookupCep(cep, signal) {
  const c = digits(cep);
  const sources = [
    [`https://viacep.com.br/ws/${c}/json/`, (j) => (j.erro ? null : { logradouro: j.logradouro, bairro: j.bairro, cidade: j.localidade, uf: j.uf })],
    [`https://brasilapi.com.br/api/cep/v1/${c}`, (j) => ({ logradouro: j.street, bairro: j.neighborhood, cidade: j.city, uf: j.state })],
  ];
  for (const [url, map] of sources) {
    try {
      const r = await fetch(url, { signal });
      if (r.status === 404) return null;
      if (!r.ok) continue;
      return map(await r.json());
    } catch (e) {
      if (e.name === "AbortError") throw e;
    }
  }
  throw new ApiError("Não consegui consultar o CEP agora. Preencha o endereço manualmente.", 0);
}
