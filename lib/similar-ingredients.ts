import { z } from "zod";

import { createClient } from "@/lib/supabase/server";

// Aviso de parecidas en el alta de una materia prima (M1 de la revisión de Soy): al escribir el nombre, las que ya
// existen con un nombre, alias o código parecido (catalog.search_components, por trigramas), para no duplicar. Lee con
// la sesión de la persona: la base decide qué ve. Un error se informa como error (no como «no hay parecidas»).
export type SimilarIngredient = { id: string; name: string; code: string };
export type SimilarSearch = { status: "ok"; items: SimilarIngredient[] } | { status: "error" };

export async function searchSimilarIngredients(query: unknown): Promise<SimilarSearch> {
  const text = z.string().max(200).safeParse(query);
  if (!text.success) return { status: "error" };
  const q = text.data
    .replace(/[^\p{L}\p{N} -]/gu, "")
    .trim()
    .slice(0, 60);
  if (q.length < 3) return { status: "ok", items: [] };
  const db = await createClient();
  const { data, error } = await db
    .schema("catalog")
    .rpc("search_components", { p_query: q, p_limit: 3 });
  if (error) return { status: "error" };
  return {
    status: "ok",
    items: data
      .filter((c) => c.kind === "ingredient")
      .map((c) => ({ id: c.id, name: c.name, code: c.code })),
  };
}
