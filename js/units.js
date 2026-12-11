// Unidades de retirada: uma por linha em "Nome | Endereço" (editável no painel, aba Loja).
export function pickupUnits(s = {}) {
  const list = String(s.pickup_units || "").split("\n").map((l) => l.trim()).filter(Boolean).map((l) => {
    const [name, ...rest] = l.split("|");
    return { name: name.trim(), address: rest.join("|").trim() };
  }).filter((u) => u.name);
  if (list.length) return list;
  return s.address ? [{ name: s.name || "Loja", address: s.address }] : [];
}
export const unitText = (u) => (u.address ? `${u.name} – ${u.address}` : u.name);
