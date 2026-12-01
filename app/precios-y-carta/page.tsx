import { redirect } from "next/navigation";

// Precios y Carta (Fase 4): por ahora la primera pestaña es Platos. El Inicio del módulo llega en el Prompt 3.
export default async function PreciosYCartaPage({ searchParams }: PageProps<"/precios-y-carta">) {
  const raw = await searchParams;
  const local = typeof raw.local === "string" ? `?local=${encodeURIComponent(raw.local)}` : "";
  redirect(`/precios-y-carta/platos${local}`);
}
