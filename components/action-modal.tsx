"use client";

import { useId, useRef, useState } from "react";
import { Pencil, Plus } from "lucide-react";

import { Button } from "@/components/ui/button";
import { Modal, SidePanel } from "@/components/ui/dialog";
import { Segmented } from "@/components/ui/segmented";
import { cn } from "@/lib/utils";

// Un alta o una propuesta con su propio flujo (su motivo, su aprobación), en una ventana corta o, con side, en un panel al costado (ADR-0036). La
// ficha única la usa para lo que no entra en el guardado en lote: agregar un producto, proponer una merma (ADR-0043).
// El formulario de adentro avisa el resultado; al cerrar, el foco vuelve al botón que lo abrió (WCAG 2.4.3).
// «Editar» en una fila de tabla (ADR-0044) usa el lápiz y un nombre accesible que dice qué se edita. En las pantallas
// sin scroll (ADR-0046) también abre lo que no entra: «Ver los 5 productos» (variante link, sin ícono) o una acción
// chica de una tarjeta (size sm).
export function ActionModal({
  label,
  title,
  description,
  variant = "outline",
  icon = "plus",
  size = "default",
  accessibleName,
  className,
  side = false,
  wide = variant === "link",
  children,
}: {
  label: string;
  title: string;
  description?: string;
  variant?: "default" | "outline" | "link";
  icon?: "plus" | "pencil" | "none";
  size?: "default" | "sm";
  accessibleName?: string;
  className?: string;
  // Al costado y de alto entero (un formulario que no entra en una ventana).
  side?: boolean;
  // Al doble de ancho (S2 de Soy, ADR-0085): los que muestran datos. «Ver los N …» (variante link) lo es siempre; las
  // altas cortas, no.
  wide?: boolean;
  children: React.ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const opener = useRef<HTMLButtonElement>(null);
  function change(next: boolean) {
    // Lo de adentro que se guarda en lote se marca con data-dirty: no se descarta sin preguntar.
    if (
      !next &&
      document.querySelector('[role="dialog"] [data-dirty="true"]') &&
      !window.confirm("Tenés cambios sin guardar. ¿Cerrar igual?")
    )
      return;
    setOpen(next);
    if (!next) requestAnimationFrame(() => opener.current?.focus());
  }
  return (
    <>
      <Button
        ref={opener}
        type="button"
        variant={variant}
        size={size}
        aria-haspopup="dialog"
        aria-expanded={open}
        aria-label={accessibleName}
        onClick={() => setOpen(true)}
        className={cn("self-start", variant === "link" && "px-0", className)}
      >
        {icon === "pencil" ? (
          <Pencil aria-hidden="true" />
        ) : icon === "plus" ? (
          <Plus aria-hidden="true" />
        ) : null}
        {label}
      </Button>
      {side ? (
        // Con la barra fija abajo, lo que recibe el foco no queda tapado (WCAG 2.4.11).
        <SidePanel
          open={open}
          onOpenChange={change}
          title={title}
          description={description}
          className="scroll-pb-28"
        >
          {children}
        </SidePanel>
      ) : (
        <Modal
          open={open}
          onOpenChange={change}
          title={title}
          description={description}
          size={wide ? "wide" : "form"}
        >
          {children}
        </Modal>
      )}
    </>
  );
}

// «Proponer merma o rendimiento»: un solo botón, y adentro se elige qué se propone (dos opciones a la vista). Cada
// formulario es el de siempre, con su aprobación.
export function ProposalModal({
  label,
  options,
}: {
  label: string;
  options: { value: string; label: string; content: React.ReactNode }[];
}) {
  const [kind, setKind] = useState(options[0]?.value ?? "");
  const name = useId();
  return (
    <ActionModal
      label={label}
      title="Proponer merma o rendimiento"
      description="No cambia el costo hasta que lo apruebe un Chef de todo el grupo, distinto de vos."
    >
      <Segmented
        name={`${name}-propuesta-tipo`}
        legend="Qué proponés"
        options={options.map((o) => ({ value: o.value, label: o.label }))}
        value={kind}
        onChange={setKind}
      />
      {options.map((o) => (
        <div key={o.value} hidden={o.value !== kind}>
          {o.content}
        </div>
      ))}
    </ActionModal>
  );
}
