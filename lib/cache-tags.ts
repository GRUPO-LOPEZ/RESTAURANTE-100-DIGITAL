import { updateTag } from "next/cache";

// Lo guardado por persona (ADR-0090) y quién lo renueva. Solo desde acciones del servidor: updateTag hace que quien
// cambió el dato lo vea en la misma respuesta. Las demás personas lo ven al recargar o en menos de 60 s.
export const CACHE_TAGS = {
  menus: "menus",
  places: "places",
  activePlace: "active-place",
  units: "catalog:units",
  rubros: "catalog:rubros",
} as const;

// Roles y permisos: cambian el menú y los locales que alguien ve.
export function refreshAccess(): void {
  updateTag(CACHE_TAGS.menus);
  updateTag(CACHE_TAGS.places);
}

// Marcas y locales del Panel de control.
export function refreshPlaces(): void {
  updateTag(CACHE_TAGS.places);
  updateTag(CACHE_TAGS.activePlace);
}

// El local elegido arriba.
export function refreshActivePlace(): void {
  updateTag(CACHE_TAGS.activePlace);
}

// Rubros y listas del catálogo (medidas incluidas).
export function refreshCatalog(): void {
  updateTag(CACHE_TAGS.rubros);
  updateTag(CACHE_TAGS.units);
}
