import { cache } from "react";

import { getMySession } from "@/lib/auth/session";
import { resolveMenuPlace } from "@/lib/costs";

// El local de Precios y Carta: el de ?local= o el del selector de arriba (ADR-0048). Una sola vez por pedido: lo usan
// el encabezado, las pestañas (el número de Alarmas) y la pantalla.
export const menuPlaceOf = cache(async (requested: string | undefined) => {
  const session = await getMySession();
  return resolveMenuPlace(session.user_id ?? undefined, requested);
});
