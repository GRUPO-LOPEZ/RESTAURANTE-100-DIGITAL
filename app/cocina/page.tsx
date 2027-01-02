import type { Metadata } from "next";

import { Tablet } from "@/components/cocina/tablet";

export const metadata: Metadata = { title: "Cocina · Grupo LF" };

export default function CocinaPage() {
  return <Tablet />;
}
