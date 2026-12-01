import { MessageCircle } from "lucide-react";

import { Badge } from "@/components/ui/badge";
import { mailStatus, whatsappLink } from "@/lib/price-list-request";
import type { PriceListRequest } from "@/lib/price-lists-data";
import { cn } from "@/lib/utils";

// Pedir la lista nueva cuando venció (ADR-0072; decisiones 14 y 15 de Soy): «Pedir por WhatsApp», que abre WhatsApp
// con el mensaje escrito, y (si se pide) el estado del pedido por mail, que sale solo desde el Gmail de la empresa.
// Sobre el aviso amarillo, el enlace va en su tono oscuro (warn-ink): el azul no llega a AA sobre pastel.
export function PriceListRequestActions({
  request,
  showMail = true,
  onWarn = false,
}: {
  request: PriceListRequest;
  showMail?: boolean;
  onWarn?: boolean;
}) {
  const link = whatsappLink(request.whatsapp, request.body);
  const mail = mailStatus(request.mail, request.email);
  return (
    <span className="flex flex-wrap items-center gap-x-3 gap-y-1">
      {showMail ? <Badge status={mail.status}>{mail.label}</Badge> : null}
      {link ? (
        <a
          href={link}
          target="_blank"
          rel="noopener noreferrer"
          className={cn(
            "inline-flex min-h-touch items-center gap-1 text-sm underline-offset-4 desk:min-h-8",
            onWarn ? "text-warn-ink underline" : "text-primary hover:underline",
          )}
        >
          <MessageCircle aria-hidden="true" className="size-4" />
          Pedir por WhatsApp
          <span className="sr-only"> (se abre en otra pestaña)</span>
        </a>
      ) : (
        <Badge status="none">Sin WhatsApp cargado</Badge>
      )}
    </span>
  );
}
