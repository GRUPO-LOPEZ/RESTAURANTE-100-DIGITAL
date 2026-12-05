"use client";

import { useRouter } from "next/navigation";

import { ReliabilityFilter, type ReliabilityOption } from "@/components/costs/reliability-filter";
import { Select } from "@/components/ui/field";

// Un filtro de la Matriz (canal, mes) con su etiqueta a la vista: hasta 5 opciones, botones (ADR-0039); más de 5, un
// desplegable que se aplica al elegir (criterio 9 de Soy). Sin JavaScript, el desplegable va en un formulario GET.
export function OptionFilter({
  path,
  name,
  label,
  keep,
  options,
}: {
  path: string;
  name: string;
  label: string;
  keep: Record<string, string>;
  options: ReliabilityOption[];
}) {
  const router = useRouter();
  const id = `filtro-${name}`;
  return (
    <div className="flex flex-wrap items-center gap-2 print:hidden">
      {options.length <= 5 ? (
        <>
          <span aria-hidden="true" className="text-sm text-ink-muted">
            {label}
          </span>
          <ReliabilityFilter path={path} name={name} label={label} keep={keep} options={options} />
        </>
      ) : (
        <form method="get" action={path} className="flex items-center gap-2">
          {Object.entries(keep).map(([k, v]) => (
            <input key={k} type="hidden" name={k} value={v} />
          ))}
          <label htmlFor={id} className="text-sm text-ink-muted">
            {label}
          </label>
          <Select
            id={id}
            name={name}
            className="w-auto"
            defaultValue={options.find((o) => o.current)?.value}
            onChange={(e) => {
              const o = options.find((x) => x.value === e.target.value);
              if (o) router.push(o.href, { scroll: false });
            }}
          >
            {options.map((o) => (
              <option key={o.value} value={o.value}>
                {o.label}
              </option>
            ))}
          </Select>
          <noscript>
            <button type="submit" className="text-sm text-primary underline">
              Aplicar
            </button>
          </noscript>
        </form>
      )}
    </div>
  );
}
