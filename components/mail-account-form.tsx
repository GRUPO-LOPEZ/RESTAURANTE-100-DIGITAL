import { saveMailAccountAction } from "@/app/configuracion/correos/actions";
import { ActionForm } from "@/components/action-form";
import { Disclosure } from "@/components/disclosure";
import { FormInput, FormTextarea } from "@/components/ui/form";
import { SegmentedField } from "@/components/ui/segmented-field";
import { ToggleField } from "@/components/ui/toggle-field";
import { MAIL_PORTS } from "@/lib/forms/schemas";
import type { MailAccountRow } from "@/lib/mail-accounts";

// El 1025 es el Mailpit de la máquina de desarrollo: en staging y producción no se ofrece (la base tampoco lo acepta).
const LOCAL = /127\.0\.0\.1|localhost/.test(process.env.NEXT_PUBLIC_SUPABASE_URL ?? "");
const PORTS = MAIL_PORTS.filter((p) => LOCAL || p !== "1025");

const PORT_LABELS: Record<(typeof MAIL_PORTS)[number], string> = {
  "465": "465 (Gmail)",
  "587": "587",
  "25": "25",
  "2525": "2525",
  "1025": "1025 (prueba)",
};

// El alta y la edición de un correo de salida (ADR-0086), en un modal corto y en dos columnas: nombre, remitente,
// usuario y contraseña de aplicación. El servidor y el puerto vienen de Gmail y van en «Más datos», cerrado. Al
// editar, la contraseña no se muestra nunca: vacía, queda la que estaba.
export function MailAccountForm({
  groupId,
  account,
  firstOne,
}: {
  groupId: string;
  account?: MailAccountRow;
  firstOne?: boolean;
}) {
  const p = account ? `correo-${account.id.slice(0, 8)}` : "correo-nuevo";
  return (
    <ActionForm
      action={saveMailAccountAction}
      schema={account ? "mailAccountEdit" : "mailAccountNew"}
      submitLabel={account ? "Guardar cambios" : "Cargar el correo"}
    >
      <input type="hidden" name="groupId" value={groupId} />
      {account ? <input type="hidden" name="mailAccountId" value={account.id} /> : null}
      <div className="grid gap-x-4 gap-y-3 desk:grid-cols-2">
        <FormInput
          id={`${p}-nombre`}
          name="name"
          label="Nombre"
          hint="Cómo lo reconocés: «Compras RAGU»."
          defaultValue={account?.name}
          required
          maxLength={80}
        />
        <FormInput
          id={`${p}-remitente`}
          name="from_address"
          label="Remitente"
          hint="La dirección desde la que sale el mail."
          type="email"
          defaultValue={account?.fromAddress}
          required
          maxLength={254}
        />
        <FormInput
          id={`${p}-usuario`}
          name="username"
          label="Usuario"
          hint="Con Gmail, la misma dirección."
          defaultValue={account?.username}
          autoComplete="off"
          required
          maxLength={254}
        />
        <FormInput
          id={`${p}-clave`}
          name="password"
          label="Contraseña de aplicación"
          hint={
            account
              ? "Guardada. Escribí una nueva solo para cambiarla."
              : "Las 16 letras que da Google."
          }
          type="password"
          autoComplete="new-password"
          placeholder={account ? "••••••••" : undefined}
          required={!account}
          maxLength={200}
        />
        <ToggleField
          id={`${p}-principal`}
          name="is_primary"
          label="Principal del grupo"
          hint="Para los mails sin local y los locales sin correo."
          defaultValue={account?.isPrimary ?? Boolean(firstOne)}
        />
        <FormTextarea
          id={`${p}-motivo`}
          name="reason"
          label="Motivo"
          hint="Queda en el historial."
          required
          rows={1}
          maxLength={500}
        />
      </div>
      <Disclosure summary="Más datos: servidor y puerto">
        <div className="grid gap-x-4 gap-y-3 desk:grid-cols-[1fr_auto]">
          <FormInput
            id={`${p}-servidor`}
            name="smtp_host"
            label="Servidor"
            defaultValue={account?.smtpHost ?? "smtp.gmail.com"}
            required
            maxLength={253}
          />
          <SegmentedField
            id={`${p}-puerto`}
            name="smtp_port"
            label="Puerto"
            options={PORTS.map((v) => ({ value: v, label: PORT_LABELS[v] }))}
            defaultValue={String(account?.smtpPort ?? 465)}
          />
        </div>
      </Disclosure>
    </ActionForm>
  );
}
