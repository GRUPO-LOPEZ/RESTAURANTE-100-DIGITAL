// «Ver en Google Maps» (P2 de Soy, revisión de staging): un enlace común a la búsqueda de Google Maps, sin la API ni
// una clave, así no tiene costo ni tarjeta. Sirve para comprobar la dirección cuando el buscador del gobierno (Georef)
// no la encuentra o no responde. Solo viaja la dirección del local, que es pública.
export function googleMapsUrl(parts: {
  address: string;
  locality?: string;
  province?: string;
}): string | null {
  const address = parts.address.trim();
  if (address.length < 3) return null;
  const query = [address, parts.locality?.trim(), parts.province?.trim(), "Argentina"]
    .filter((p): p is string => Boolean(p))
    .join(", ");
  return `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(query)}`;
}
