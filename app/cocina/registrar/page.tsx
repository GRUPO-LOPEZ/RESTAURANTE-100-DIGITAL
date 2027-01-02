import type { Metadata } from "next";
import Link from "next/link";
import * as React from "react";

import { RegisterForm } from "@/components/cocina/register-form";
import { getKitchenPlaces, getPlaceKitchen } from "@/lib/kitchen-data";
import { createClient } from "@/lib/supabase/server";

export const metadata: Metadata = { title: "Registrar tablet · Grupo LF" };

async function Places() {
  const client = await createClient();
  const [places, restaurants] = await Promise.all([
    getKitchenPlaces(),
    client.schema("org").from("restaurants").select("id, group_id"),
  ]);
  const groups = new Map((restaurants.data ?? []).map((x) => [x.id, x.group_id]));
  const kitchens = await Promise.all(
    places.map(async (place) => ({
      place,
      kitchen: await getPlaceKitchen(place.id, groups.get(place.id)!),
    })),
  );
  const options = kitchens.flatMap(({ place, kitchen }) =>
    kitchen?.canDevices
      ? kitchen.stations
          .filter((s) => s.enabled)
          .map((s) => ({ value: `${place.id}:${s.id}`, label: `${place.name} · ${s.name}` }))
      : [],
  );
  return options.length === 0 ? (
    <p className="text-base text-ink">
      No tenés partidas donde registrar tablets. El local las habilita en su ficha, en la tarjeta
      «Cocina».
    </p>
  ) : (
    <RegisterForm options={options} />
  );
}

export default function RegisterTabletPage() {
  return (
    <main className="mx-auto flex w-full max-w-md flex-col gap-6 p-6">
      <h1 className="text-2xl font-semibold text-ink">Registrar esta tablet</h1>
      <React.Suspense fallback={<p className="text-base text-ink-muted">Cargando…</p>}>
        <Places />
      </React.Suspense>
      <Link href="/" className="text-primary underline-offset-4 hover:underline">
        ← Volver
      </Link>
    </main>
  );
}
