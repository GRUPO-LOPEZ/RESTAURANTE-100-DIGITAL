import { setRestaurantMailAccountAction } from "@/app/configuracion/correos/actions";
import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { Badge } from "@/components/ui/badge";
import { FormSelect, FormTextarea } from "@/components/ui/form";
import { SegmentedField } from "@/components/ui/segmented-field";
import { MAIL_STATUS, getMailChoices } from "@/lib/mail-accounts";
import { createClient } from "@/lib/supabase/server";

// El correo de salida de un local, en su ficha (P5 de Soy, ADR-0086): cuál usa y si está conectado. Lo cambia quien
// edita el local, aparte del guardado de la ficha y con su motivo (como «Cerrar el local»). Sin correo propio, usa el
// principal del grupo. Lo ve solo quien ve las cuentas (la política de la tabla): los demás no ven el bloque.
export async function PlaceMailAccount({
  placeId,
  editable,
}: {
  placeId: string;
  editable: boolean;
}) {
  const supabase = await createClient();
  const { data: place } = await supabase
    .schema("org")
    .from("restaurants")
    .select("group_id, mail_account_id")
    .eq("id", placeId)
    .maybeSingle();
  if (!place) return null;
  const choices = await getMailChoices(place.group_id);
  if (choices.length === 0 && !place.mail_account_id) {
    return (
      <Block>
        <p className="text-sm text-ink">
          Todavía no hay correos cargados: los mails de Compras quedan en cola. Los carga Dirección
          en Panel de control → Correos.
        </p>
      </Block>
    );
  }
  const own = choices.find((c) => c.id === place.mail_account_id);
  const primary = choices.find((c) => c.isPrimary);
  const used = own ?? primary;
  const options = [
    { value: "", label: primary ? `El principal (${primary.name})` : "El principal del grupo" },
    ...choices.filter((c) => !c.isPrimary).map((c) => ({ value: c.id, label: c.name })),
  ];
  return (
    <Block>
      <div className="flex flex-wrap items-center gap-2">
        <span className="text-base text-ink">
          {used ? `${used.name}${own ? "" : " (el principal)"}` : "Ninguno: no hay principal"}
        </span>
        {used ? (
          <Badge status={MAIL_STATUS[used.status].status}>{MAIL_STATUS[used.status].label}</Badge>
        ) : (
          <Badge status="warn">Quedan en cola</Badge>
        )}
      </div>
      {used ? <p className="text-sm text-ink-muted">{used.fromAddress}</p> : null}
      {editable ? (
        <ActionModal
          label="Cambiar"
          icon="pencil"
          size="sm"
          accessibleName="Cambiar el correo de salida del local"
          title="Correo de salida del local"
          description="Desde qué correo salen los mails de Compras de este local."
        >
          <ActionForm
            action={setRestaurantMailAccountAction}
            schema="mailAccountArchive"
            submitLabel="Guardar"
          >
            <input type="hidden" name="placeId" value={placeId} />
            {options.length <= 5 ? (
              <SegmentedField
                id="local-correo"
                name="mail_account_id"
                label="Correo"
                options={options}
                defaultValue={own?.id ?? ""}
              />
            ) : (
              <FormSelect
                id="local-correo"
                name="mail_account_id"
                label="Correo"
                defaultValue={own?.id ?? ""}
              >
                {options.map((o) => (
                  <option key={o.value} value={o.value}>
                    {o.label}
                  </option>
                ))}
              </FormSelect>
            )}
            <FormTextarea
              id="local-correo-motivo"
              name="reason"
              label="Motivo"
              hint="Queda en el historial."
              required
              maxLength={500}
            />
          </ActionForm>
        </ActionModal>
      ) : null}
    </Block>
  );
}

function Block({ children }: { children: React.ReactNode }) {
  return (
    <section
      aria-labelledby="local-correo-titulo"
      className="mt-3 flex flex-col gap-1 border-t border-line pt-3"
    >
      <h3 id="local-correo-titulo" className="text-sm font-semibold text-ink">
        Correo de salida
      </h3>
      {children}
    </section>
  );
}
