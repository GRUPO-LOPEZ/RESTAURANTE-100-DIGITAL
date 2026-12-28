import { Tabs } from "@/components/ui/tabs";
import { getMenus } from "@/lib/auth/session";

export type PanelTab =
  "estructura" | "usuarios" | "roles" | "catalogo" | "precios" | "correos" | "salud" | "cocina";

// Las solapas del Panel de control (P1 de Soy, revisión de staging): lo que se administra, arriba y a la vista, en vez
// de la fila «También en el Panel:» del pie, que Soy no encontró. Cada solapa sale solo si la persona entra a esa
// pantalla (los mismos menús que usa requireMenu); la base vuelve a controlar cada cambio.
export async function PanelTabs({ current }: { current: PanelTab }) {
  const menus = await getMenus();
  const items = [
    ...(menus.structure
      ? [{ href: "/configuracion", label: "Estructura", current: current === "estructura" }]
      : []),
    ...(menus.kitchen
      ? [{ href: "/configuracion/cocina", label: "Cocina", current: current === "cocina" }]
      : []),
    ...(menus.users
      ? [{ href: "/usuarios", label: "Usuarios", current: current === "usuarios" }]
      : []),
    ...(menus.roles
      ? [{ href: "/roles", label: "Roles y permisos", current: current === "roles" }]
      : []),
    ...(menus.catalogSettings
      ? [
          {
            href: "/materias-primas/configuracion",
            label: "Configuración del catálogo",
            current: current === "catalogo",
          },
        ]
      : []),
    ...(menus.pricesConfigure
      ? [
          {
            href: "/configuracion/precios",
            label: "Configuración de precios",
            current: current === "precios",
          },
        ]
      : []),
    ...(menus.mailAccounts
      ? [{ href: "/configuracion/correos", label: "Correos", current: current === "correos" }]
      : []),
    ...(menus.systemHealth
      ? [
          {
            href: "/configuracion/salud",
            label: "Salud del sistema",
            current: current === "salud",
          },
        ]
      : []),
  ];
  // Con una sola, no hay entre qué elegir.
  if (items.length < 2) return null;
  return <Tabs label="Secciones del Panel de control" items={items} />;
}
