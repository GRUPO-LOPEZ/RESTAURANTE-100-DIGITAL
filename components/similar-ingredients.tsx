"use client";

import * as React from "react";
import Link from "next/link";
import { useWatch } from "react-hook-form";
import { ChevronDown, ExternalLink } from "lucide-react";

import type { SimilarSearch } from "@/lib/similar-ingredients";

// Aviso de parecidas (M1 de la revisión de Soy): mientras se escribe el nombre del alta, las materias primas que ya
// existen con un nombre parecido, para no cargar dos veces la misma. Es solo un aviso: no frena el alta. Se busca desde
// 3 letras, 300 ms después de la última tecla, y una búsqueda vieja se cancela. Muestra hasta 3 (el modal no crece) y
// anuncia solo el resumen, con calma (role="status").
export function SimilarIngredients() {
  const name = (useWatch({ name: "name" }) as string | undefined) ?? "";
  const query = name.trim();
  const [found, setFound] = React.useState<{ query: string; result: SimilarSearch } | null>(null);

  React.useEffect(() => {
    if (query.length < 3) return;
    const abort = new AbortController();
    const timer = setTimeout(() => {
      fetch(`/materias-primas/parecidas?${new URLSearchParams({ q: query })}`, {
        signal: abort.signal,
        cache: "no-store",
      })
        .then((r) => (r.ok ? (r.json() as Promise<SimilarSearch>) : { status: "error" as const }))
        .then((result) => setFound({ query, result }))
        .catch(() => {
          if (!abort.signal.aborted) setFound({ query, result: { status: "error" } });
        });
    }, 300);
    return () => {
      clearTimeout(timer);
      abort.abort();
    };
  }, [query]);

  // Solo lo que corresponde al nombre de ahora (una respuesta de antes no se muestra).
  const current = query.length >= 3 && found?.query === query ? found.result : null;
  const items = current?.status === "ok" ? current.items : [];
  const summary =
    current?.status === "error"
      ? "No pudimos buscar parecidas."
      : items.length === 1
        ? "Ya existe 1 parecida."
        : items.length > 1
          ? `Ya existen ${items.length} parecidas.`
          : "";
  return (
    <>
      {/* Solo el resumen se anuncia; la lista queda fuera de la región para no releerla en cada tecla. */}
      <p role="status" className="sr-only">
        {summary}
      </p>
      {current?.status === "error" ? (
        <p className="text-sm text-ink-muted">No pudimos buscar parecidas.</p>
      ) : null}
      {items.length > 0 ? (
        <div className="flex flex-col gap-1 rounded-sm bg-warn px-3 py-2 text-sm text-warn-ink">
          <p className="font-medium">¿Es alguna de estas? Ya existen:</p>
          <ul className="flex flex-col">
            {items.map((i) => (
              <li key={i.id}>
                <Link
                  href={`/materias-primas/${i.id}`}
                  target="_blank"
                  className="inline-flex min-h-touch items-center gap-1 underline underline-offset-4 desk:min-h-control-sm"
                >
                  {i.name} ({i.code})
                  <ExternalLink aria-hidden="true" className="size-4 shrink-0" />
                  <span className="sr-only"> (se abre en otra pestaña)</span>
                </Link>
              </li>
            ))}
          </ul>
        </div>
      ) : null}
    </>
  );
}

// «Ver los criterios» (M1): cómo se nombra una materia prima, con ejemplos de bien y mal. Cerrado por defecto, para
// que el modal del alta siga sin scroll.
export function IngredientCriteria() {
  return (
    <details className="group rounded-sm border border-line px-3 text-sm text-ink">
      <summary className="flex min-h-touch cursor-pointer items-center font-medium text-primary desk:min-h-control-sm">
        Ver los criterios
        <ChevronDown
          aria-hidden="true"
          className="ml-1 size-4 transition-transform group-open:rotate-180"
        />
      </summary>
      <ul className="grid list-disc gap-x-8 gap-y-1 pb-2 pl-5 sm:grid-cols-2">
        <li>
          Sin marca: <span className="font-medium">Queso mozzarella</span>, no «Mozzarella La
          Serenísima».
        </li>
        <li>
          En singular: <span className="font-medium">Tomate perita</span>, no «Tomates peritas».
        </li>
        <li>
          Qué es y después el corte: <span className="font-medium">Carne de vaca, vacío</span>, no
          «Vacío».
        </li>
        <li>
          Sin abreviar: <span className="font-medium">Aceite de oliva</span>, no «Ac. oliva».
        </li>
      </ul>
    </details>
  );
}
