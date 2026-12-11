import { Suspense } from "react";

import {
  archiveMailAccountAction,
  checkMailAccountAction,
} from "@/app/configuracion/correos/actions";
import { ActionForm } from "@/components/action-form";
import { ActionModal } from "@/components/action-modal";
import { AppShell, Loading } from "@/components/app-shell";
import { MailAccountForm } from "@/components/mail-account-form";
import { PanelTabs } from "@/components/panel-tabs";
import { Badge } from "@/components/ui/badge";
import { DataTable, type DataColumn } from "@/components/ui/data-table";
import { FormTextarea } from "@/components/ui/form";
import { Notice } from "@/components/ui/notice";
import { EmptyState } from "@/components/ui/states";
import { requireMenu } from "@/lib/auth/session";
import { MAIL_STATUS, getMailAccounts, type MailAccountRow } from "@/lib/mail-accounts";
import { createClient } from "@/lib/supabase/server";

// Correos de salida (P5 de la revisión de Soy, ADR-0086): desde qué Gmail salen los mails de Compras. Una tabla con
// el estado de cada uno («Conectado», «No conecta», «Sin probar»), qué locales lo usan y «Probar conexión». La
// contraseña se carga en el alta y nunca vuelve a la pantalla. Lo administran el Superadministrador y Dirección
// (org.mail_accounts del grupo); el correo de cada local se elige en su ficha.
export default function CorreosPage() {
  return (
    <AppShell
      title="Correos de salida"
      meta={<span className="text-sm text-ink-muted">desde dónde salen los mails de Compras</span>}
      actions={
        <Suspense fallback={null}>
          <NewAccount />
        </Suspense>
      }
    >
      <Suspense fallback={null}>
        <PanelTabs current="correos" />
      </Suspense>
      <Suspense fallback={<Loading kind="sheet" />}>
        <Accounts />
      </Suspense>
    </AppShell>
  );
}

async function groupId(): Promise<string | null> {
  const supabase = await createClient();
  const { data } = await supabase
    .schema("core")
    .rpc("permitted_group_ids", { p_permission: "org.mail_accounts" });
  // Hoy hay un solo grupo. Si se suman otros, la pantalla va a tener que elegirlo.
  return Array.isArray(data) && typeof data[0] === "string" ? data[0] : null;
}

async function NewAccount() {
  await requireMenu("mailAccounts");
  const group = await groupId();
  if (!group) return null;
  const accounts = await getMailAccounts(group);
  return (
    <ActionModal
      label="Nuevo correo"
      variant="default"
      title="Nuevo correo de salida"
      description="Un Gmail de la empresa, con su contraseña de aplicación. Se guarda cifrada y no se vuelve a mostrar."
    >
      <MailAccountForm groupId={group} firstOne={accounts.length === 0} />
    </ActionModal>
  );
}

const dateTime = new Intl.DateTimeFormat("es-AR", {
  dateStyle: "short",
  timeStyle: "short",
  timeZone: "America/Argentina/Buenos_Aires",
});

async function Accounts() {
  await requireMenu("mailAccounts");
  const group = await groupId();
  if (!group) return <Notice status="warn">No encontramos el grupo. Probá de nuevo.</Notice>;
  const accounts = await getMailAccounts(group);
  const primary = accounts.find((a) => a.isPrimary);

  const columns: DataColumn<MailAccountRow>[] = [
    {
      key: "nombre",
      header: "Correo",
      wrap: true,
      mobile: "title",
      cell: (a) => (
        <span className="flex flex-col">
          <span className="flex flex-wrap items-center gap-2 font-medium text-ink">
            {a.name}
            {a.isPrimary ? <Badge status="info">Principal</Badge> : null}
          </span>
          <span className="text-sm text-ink-muted">{a.fromAddress}</span>
        </span>
      ),
    },
    {
      key: "estado",
      header: "Estado",
      mobile: "status",
      cell: (a) => (
        <span className="flex flex-col items-start gap-1">
          <Badge status={MAIL_STATUS[a.status].status}>{MAIL_STATUS[a.status].label}</Badge>
          {a.statusCheckedAt ? (
            <span className="text-sm text-ink-muted">
              {dateTime.format(new Date(a.statusCheckedAt))}
            </span>
          ) : null}
          {a.status === "failing" && a.statusDetail ? (
            <span className="text-sm text-ink">{a.statusDetail}</span>
          ) : null}
        </span>
      ),
    },
    {
      key: "locales",
      header: "Locales que lo usan",
      wrap: "narrow",
      cell: (a) =>
        a.restaurants.length > 0
          ? a.restaurants.join(", ")
          : a.isPrimary
            ? "Los que no tienen correo propio"
            : "Ninguno",
    },
    {
      key: "acciones",
      header: "Acciones",
      mobile: "action",
      cell: (a) => (
        <span className="flex flex-wrap items-start gap-2">
          <ActionForm
            action={checkMailAccountAction}
            submitLabel="Probar conexión"
            submitName={`Probar conexión de ${a.name}`}
            variant="outline"
            pendingLabel="Probando…"
          >
            <input type="hidden" name="mailAccountId" value={a.id} />
          </ActionForm>
          <ActionModal
            label="Editar"
            icon="pencil"
            accessibleName={`Editar ${a.name}`}
            title={`Editar ${a.name}`}
            description="La contraseña no se muestra: dejala vacía para mantener la que está."
          >
            <MailAccountForm groupId={group} account={a} />
          </ActionModal>
          {!a.isPrimary && a.restaurants.length === 0 ? (
            <ActionModal
              label="Dar de baja"
              icon="none"
              accessibleName={`Dar de baja ${a.name}`}
              title={`Dar de baja ${a.name}`}
              description="Deja de usarse. No se borra: queda en el historial."
            >
              <ActionForm
                action={archiveMailAccountAction}
                schema="mailAccountArchive"
                submitLabel="Dar de baja"
                variant="destructive"
              >
                <input type="hidden" name="mailAccountId" value={a.id} />
                <FormTextarea
                  id={`correo-baja-${a.id.slice(0, 8)}`}
                  name="reason"
                  label="Motivo"
                  hint="Queda en el historial."
                  required
                  maxLength={500}
                />
              </ActionForm>
            </ActionModal>
          ) : null}
        </span>
      ),
    },
  ];

  return (
    <div className="flex flex-col gap-4">
      {accounts.length > 0 && !primary ? (
        <Notice status="warn">
          Ningún correo es el principal: los pedidos de lista y los locales sin correo propio quedan
          en cola. Editá uno y marcalo como principal.
        </Notice>
      ) : null}
      <DataTable
        caption="Correos de salida"
        columns={columns}
        rows={accounts}
        rowKey={(a) => a.id}
        empty={
          <EmptyState title="Todavía no hay correos cargados.">
            Mientras tanto, los mails de Compras quedan en cola y no se pierde ninguno. Cargá el
            Gmail de la empresa con «+ Nuevo correo».
          </EmptyState>
        }
      />
    </div>
  );
}
