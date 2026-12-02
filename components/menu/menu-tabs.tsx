import { Tabs } from "@/components/ui/tabs";
import { getMenus } from "@/lib/auth/session";

// Las pestañas de Precios y Carta (decisión 1 de Soy: una sola entrada en el menú, con pestañas adentro). Van en la
// ruta, así «← Volver», los enlaces y el selector de local funcionan como en el resto. Las que todavía no tienen
// contenido (Inicio, Cartas, Matriz, Alarmas, Simulador, Decisiones) no se muestran (ADR-0075).
export async function MenuTabs({ current }: { current: "platos" | "configuracion" }) {
  const menus = await getMenus();
  const items = [
    { href: "/precios-y-carta/platos", label: "Platos", current: current === "platos" },
    ...(menus.menuMargins
      ? [
          {
            href: "/precios-y-carta/configuracion",
            label: "Configuración",
            current: current === "configuracion",
          },
        ]
      : []),
  ];
  return <Tabs label="Secciones de Precios y Carta" items={items} />;
}
