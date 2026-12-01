import { Suspense, type ReactNode } from "react";
import { redirect } from "next/navigation";

// Precios y Carta (Fase 4): por ahora la primera pestaña es Platos. El Inicio del módulo llega en el Prompt 3. La
// dirección se lee dentro de Suspense (Next 16: lo dinámico no va fuera de un límite).
export default function PreciosYCartaPage({ searchParams }: PageProps<"/precios-y-carta">) {
  return (
    <Suspense fallback={null}>
      <Go searchParams={searchParams} />
    </Suspense>
  );
}

async function Go({
  searchParams,
}: {
  searchParams: PageProps<"/precios-y-carta">["searchParams"];
}): Promise<ReactNode> {
  const raw = await searchParams;
  const local = typeof raw.local === "string" ? `?local=${encodeURIComponent(raw.local)}` : "";
  redirect(`/precios-y-carta/platos${local}`);
}
