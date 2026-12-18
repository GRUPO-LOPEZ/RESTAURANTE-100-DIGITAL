import type { NextRequest } from "next/server";
import { NextResponse } from "next/server";

import { searchSimilarIngredients } from "@/lib/similar-ingredients";
import { createClient } from "@/lib/supabase/server";

// Las materias primas parecidas al nombre que se está escribiendo en el alta (M1): ?q=texto. Es una ruta GET, como la
// búsqueda de la planilla de recetas (ADR-0047), porque corre mientras se escribe y las acciones de servidor van de a
// una. Lee con la sesión de la persona; sin sesión, 401; sin catalog.view en ningún alcance, 403. Sin caché.
export async function GET(request: NextRequest) {
  const db = await createClient();
  const { data: claims } = await db.auth.getClaims();
  if (!claims?.claims) return new NextResponse("Sin sesión", { status: 401 });
  const { data: canView } = await db
    .schema("core")
    .rpc("has_permission_anywhere", { p_permission: "catalog.view" });
  if (canView !== true) return new NextResponse("Sin permiso", { status: 403 });
  const result = await searchSimilarIngredients(request.nextUrl.searchParams.get("q") ?? "");
  return NextResponse.json(result, { headers: { "cache-control": "no-store" } });
}
