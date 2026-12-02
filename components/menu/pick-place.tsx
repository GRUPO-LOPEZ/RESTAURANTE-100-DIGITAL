import Link from "next/link";

import { buttonVariants } from "@/components/ui/button";
import { Select } from "@/components/ui/field";

// Con «Todos mis locales» arriba: el local se elige acá mismo, en una línea (criterio 2 de Soy; hasta 5, botones; más,
// un desplegable). Son enlaces y un formulario común: funcionan sin JavaScript y el ?local= se aplica al llegar
// (ADR-0048). Mismo patrón que la orden de compra nueva.
export function PickPlace({
  places,
  path,
  question,
}: {
  places: { id: string; name: string }[];
  path: string;
  question: string;
}) {
  return (
    <div className="flex flex-wrap items-center gap-2" role="group" aria-labelledby="carta-local">
      <span id="carta-local" className="text-base font-medium text-ink">
        {question}
      </span>
      {places.length <= 5 ? (
        places.map((p) => (
          <Link
            key={p.id}
            href={`${path}?local=${p.id}`}
            className={buttonVariants({ variant: "outline" })}
          >
            {p.name}
          </Link>
        ))
      ) : (
        <form method="get" action={path} className="flex flex-wrap items-center gap-2">
          <label htmlFor="carta-local-elegir" className="sr-only">
            Local
          </label>
          <Select id="carta-local-elegir" name="local" defaultValue="" className="w-auto">
            <option value="" disabled>
              Elegí el local
            </option>
            {places.map((p) => (
              <option key={p.id} value={p.id}>
                {p.name}
              </option>
            ))}
          </Select>
          <button type="submit" className={buttonVariants()}>
            Aplicar
          </button>
        </form>
      )}
    </div>
  );
}
