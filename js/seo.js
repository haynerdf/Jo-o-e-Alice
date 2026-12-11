// SEO dinâmico: título da aba, descrição e dados estruturados do produto aberto,
// e link direto (#/produto/ID) para compartilhar.
import { SITE_URL } from "./config.js";

const baseDesc = document.querySelector('meta[name="description"]')?.content || "";
const ROUTE = /^#\/produto\/([\w-]+)$/;

export const productFromHash = () => location.hash.match(ROUTE)?.[1] ?? null;

const setDesc = (text) => document.querySelector('meta[name="description"]')?.setAttribute("content", text);
const ldNode = () => {
  let n = document.getElementById("ld-product");
  if (!n) { n = document.createElement("script"); n.type = "application/ld+json"; n.id = "ld-product"; document.head.appendChild(n); }
  return n;
};

export function showProduct(p, storeName) {
  history.replaceState(null, "", `#/produto/${p.id}`);
  document.title = `${p.name} | ${storeName || "João e Alice Kids"}`;
  setDesc(`${p.name}${p.desc ? " – " + p.desc : ""}. Compre pelo site e combine o pagamento no WhatsApp.`.slice(0, 300));
  const data = {
    "@context": "https://schema.org", "@type": "Product", name: p.name, description: p.desc || p.name,
    sku: p.ref || p.id, url: `${SITE_URL}#/produto/${p.id}`,
    ...(p.img?.startsWith("imagens/") ? { image: SITE_URL + p.img } : {}),
  };
  if (p.price > 0) {
    data.offers = {
      "@type": "Offer", priceCurrency: "BRL", price: Number(p.price).toFixed(2),
      availability: p.soldOut ? "https://schema.org/OutOfStock" : "https://schema.org/InStock", url: data.url,
    };
  }
  if (p.ratingN > 0) data.aggregateRating = { "@type": "AggregateRating", ratingValue: String(p.rating), reviewCount: String(p.ratingN) };
  ldNode().textContent = JSON.stringify(data);
}

/** title = título normal da página (o app sabe qual é, pois vem do banco). */
export function clearProduct(title) {
  history.replaceState(null, "", location.pathname + location.search);
  if (title) document.title = title;
  setDesc(baseDesc);
  document.getElementById("ld-product")?.remove();
}
