import { describe, expect, it, vi } from "vitest";
import { cuitValido } from "@/supabase/functions/leer-factura/cuit";
import { interpretarLectura } from "@/supabase/functions/leer-factura/lector";
import {
  ErrorLectura,
  leerFacturaConIA,
  type Cliente,
} from "@/supabase/functions/leer-factura/leerConIA";
import {
  manejarLectura,
  type Cierre,
  type Dependencias,
} from "@/supabase/functions/leer-factura/manejar";
import { lecturaDeMentira } from "@/supabase/functions/leer-factura/mentira";
import { queRevisar } from "@/supabase/functions/leer-factura/revisar";

// Lector de facturas con IA (ADR-0087). Todos los datos son inventados y NINGUNA prueba llama a la API real.
const base = {
  es_comprobante: true,
  motivo: "",
  tipo: "factura",
  letra: "A",
  emisor_razon_social: "Proveedor de Ejemplo SA",
  emisor_cuit: "30-12345678-1",
  punto_venta: "00003",
  numero: "00001234",
  fecha_emision: "2026-12-10",
  fecha_vencimiento: "",
  neto_gravado: 1000,
  no_gravado: 0,
  exento: 0,
  iva: [{ alicuota: 21, base: 1000, importe: 210 }],
  percepciones: [{ detalle: "IIBB CABA", importe: 30 }],
  otros_impuestos: 0,
  total: 1240,
  cae: "86450123456789",
  remitos: [],
  dudas: "",
  renglones: [
    {
      codigo: "A1",
      descripcion: "Harina 000",
      cantidad: 10,
      unidad: "kg",
      precio_unitario: 100,
      subtotal: 1000,
    },
  ],
};
const leida = (x: object = {}) => {
  const r = interpretarLectura(JSON.stringify({ ...base, ...x }));
  if (!r.ok) throw new Error(r.error);
  return r.propuesta;
};
const HOY = "2026-12-17";
const campos = (x: object) => queRevisar(leida(x), HOY).map((r) => r.campo);
const LOCAL = "11111111-1111-4111-8111-111111111111";
const PERSONA = "22222222-2222-4222-8222-222222222222";

describe("interpretar y revisar", () => {
  it("factura correcta: nada para revisar", () => {
    expect(leida()).toMatchObject({
      cuit: "30123456781",
      punto_venta: 3,
      numero: 1234,
      fecha: "2026-12-10",
      total: 1240,
      cae: "86450123456789",
    });
    expect(queRevisar(leida(), HOY)).toEqual([]);
  });
  it("marca lo que falta o no cierra", () => {
    expect(campos({ emisor_cuit: "30-12345678-2" })).toEqual(["cuit"]);
    expect(campos({ total: 1250 })).toEqual(["total"]);
    expect(campos({ cae: "" })).toEqual(["cae"]);
    expect(campos({ fecha_emision: "2027-01-01" })).toEqual(["fecha"]);
    expect(campos({ dudas: "El número está borroso" })).toEqual(["general"]);
  });
  it("factura B: sin IVA discriminado, cierra igual", () => {
    expect(
      campos({
        letra: "B",
        iva: [],
        percepciones: [],
        neto_gravado: 0,
        no_gravado: 1240,
        // En B el precio del renglón es el final.
        renglones: [{ ...base.renglones[0], precio_unitario: 124, subtotal: 1240 }],
      }),
    ).toEqual([]);
  });
  it("controla cada renglón y que sumen el neto", () => {
    const [r] = base.renglones;
    expect(campos({ renglones: [{ ...r, subtotal: 900 }] })).toEqual(["renglones", "renglones"]);
    expect(campos({ renglones: [{ ...r, cantidad: 9, subtotal: 900 }] })).toEqual(["renglones"]);
    expect(campos({ renglones: [{ ...r, bonificacion_pct: 10, subtotal: 900 }] })).toEqual([
      "renglones",
    ]);
  });
  it("lleva a la propuesta lo que la factura necesita", () => {
    expect(
      leida({
        receptor_cuit: "30-71234567-1",
        cae_vencimiento: "2026-12-20",
        percepciones: [{ detalle: "IIBB", importe: 30, tipo: "iibb", jurisdiccion: "CABA" }],
      }),
    ).toMatchObject({
      receptor_cuit: "30712345671",
      cae_vencimiento: "2026-12-20",
      percepciones: [{ tipo: "iibb", jurisdiccion: "CABA", importe: 30 }],
      items: [{ descripcion: "Harina 000", clase: "mercaderia", subtotal: 1000 }],
    });
  });
  it("un remito o un JSON roto dan error claro", () => {
    expect(
      interpretarLectura(
        JSON.stringify({ ...base, es_comprobante: false, motivo: "es un remito" }),
      ),
    ).toEqual({
      ok: false,
      error: "No parece un comprobante: es un remito.",
    });
    expect(interpretarLectura("{roto").ok).toBe(false);
  });
  it("CUIT", () => {
    expect(cuitValido("30-12345678-1")).toBe(true);
    expect(cuitValido("30-12345678-3")).toBe(false);
  });
  it("la lectura de mentira es una factura que se interpreta y deja algo para revisar", () => {
    const r = interpretarLectura(lecturaDeMentira().texto);
    expect(r.ok).toBe(true);
    if (r.ok) expect(queRevisar(r.propuesta, HOY).length).toBeGreaterThan(0);
  });
});

describe("llamada a la IA (con un cliente de mentira)", () => {
  const cliente = (stop_reason = "end_turn", model = "claude-sonnet-5-5") => {
    const create = vi.fn().mockResolvedValue({
      model,
      stop_reason,
      content: [{ type: "text", text: "{}" }],
      usage: { input_tokens: 6000, output_tokens: 2000 },
    });
    return { create, cliente: { beta: { messages: { create } } } as unknown as Cliente };
  };
  const foto = { bytes: new Uint8Array([1, 2, 3]), tipo: "image/jpeg" as const };
  it("manda todas las páginas y calcula el costo", async () => {
    const c = cliente();
    const r = await leerFacturaConIA({ archivos: [foto, foto], cliente: c.cliente });
    const pedido = c.create.mock.calls[0]![0] as {
      model: string;
      messages: { content: { type: string }[] }[];
    };
    expect(pedido.model).toBe("claude-sonnet-5-5");
    expect(pedido.messages[0]!.content.map((b) => b.type)).toEqual(["image", "image", "text"]);
    expect(r.uso.usd).toBeCloseTo(0.032, 6);
  });
  it("Haiku no lleva el respaldo y la región de EE. UU. suma el 10 %", async () => {
    const c = cliente("end_turn", "claude-haiku-5-5");
    const r = await leerFacturaConIA({
      archivos: [foto],
      cliente: c.cliente,
      modelo: "claude-haiku-5-5",
      region: "us",
    });
    const pedido = c.create.mock.calls[0]![0] as Record<string, unknown>;
    expect(pedido.fallbacks).toBeUndefined();
    expect(pedido.inference_geo).toBe("us");
    expect(r.uso.usd).toBeCloseTo(((6000 * 0.1 + 2000 * 0.5) / 1e6) * 1.1, 9);
  });
  it("si el modelo se niega o se corta, tira un error con código fijo", async () => {
    await expect(
      leerFacturaConIA({ archivos: [foto], cliente: cliente("refusal").cliente }),
    ).rejects.toMatchObject({ codigo: "refusal" });
    await expect(
      leerFacturaConIA({ archivos: [foto], cliente: cliente("max_tokens").cliente }),
    ).rejects.toMatchObject({ codigo: "too_long" });
  });
  it("si la API falla, el error no lleva el texto original", async () => {
    const create = vi
      .fn()
      .mockRejectedValue(Object.assign(new Error("clave-secreta y Harina 000"), { status: 500 }));
    const c = { beta: { messages: { create } } } as unknown as Cliente;
    const e = await leerFacturaConIA({ archivos: [foto], cliente: c }).catch((x: Error) => x);
    expect(e).toMatchObject({ codigo: "model_error" });
    expect((e as Error).message).not.toContain("clave-secreta");
  });
});

describe("la función de servidor", () => {
  const pedido = (tipo = "image/jpeg", bytes = 10, local: string | null = LOCAL) => {
    const f = new FormData();
    if (local) f.append("local", local);
    const contenido = new Uint8Array(bytes);
    contenido.set(
      tipo === "application/pdf"
        ? [0x25, 0x50, 0x44, 0x46]
        : tipo === "image/png"
          ? [0x89, 0x50, 0x4e, 0x47]
          : [0xff, 0xd8, 0xff],
    );
    f.append("archivo", new File([contenido], "f", { type: tipo }));
    const r = new Request("https://x.test", { method: "POST", body: f });
    return new Request(r, {
      headers: { ...Object.fromEntries(r.headers), "content-length": String(bytes + 400) },
    });
  };
  const armar = (x: Partial<Dependencias> = {}) => {
    const leer = vi.fn().mockResolvedValue({
      texto: JSON.stringify(base),
      uso: { modelo: "m", entrada: 1, salida: 2, usd: 0.5 },
    });
    const cerrar = vi.fn<(c: Cierre) => Promise<string | null>>().mockResolvedValue("prop-1");
    const empezar = vi.fn().mockResolvedValue({ resultado: "ok", corrida: "corrida-1" });
    const d: Dependencias = {
      disponible: true,
      persona: async () => PERSONA,
      empezar,
      cerrar,
      leer,
      hoy: () => HOY,
      ahora: () => 1000,
      ...x,
    };
    return { d, leer, cerrar, empezar };
  };

  it("devuelve la propuesta y qué revisar, y cierra la lectura con los números", async () => {
    const { d, cerrar } = armar();
    const r = await manejarLectura(pedido(), d);
    expect(r.status).toBe(200);
    expect(await r.json()).toMatchObject({
      propuesta: { total: 1240 },
      revisar: [],
      lectura: "corrida-1",
      propuesta_id: "prop-1",
    });
    expect(cerrar).toHaveBeenCalledTimes(1);
    expect(cerrar.mock.calls[0]![0]).toMatchObject({
      estado: "ok",
      persona: PERSONA,
      archivos: 1,
      entrada: 1,
      salida: 2,
      usd: 0.5,
      error: null,
    });
  });
  it.each([
    ["sin sesión", { persona: async () => null }, 401],
    ["sin clave", { disponible: false }, 503],
    ["sin permiso", { empezar: async () => ({ resultado: "denied" as const }) }, 403],
    ["ya tiene lecturas en curso", { empezar: async () => ({ resultado: "busy" as const }) }, 429],
    [
      "tope del día",
      { empezar: async () => ({ resultado: "daily_limit" as const, alcance: "person" }) },
      429,
    ],
    [
      "la base no responde",
      {
        empezar: async () => {
          throw new Error("base caída");
        },
      },
      502,
    ],
  ])("%s: no llama a la IA", async (_n, x, status) => {
    const { d, leer } = armar(x as Partial<Dependencias>);
    expect((await manejarLectura(pedido(), d)).status).toBe(status);
    expect(leer).not.toHaveBeenCalled();
  });
  it("valida los archivos antes de gastar el tope", async () => {
    const { d, empezar } = armar();
    expect((await manejarLectura(pedido("image/heic"), d)).status).toBe(400);
    expect((await manejarLectura(pedido("image/jpeg", 7 * 1024 * 1024 + 1), d)).status).toBe(400);
    expect((await manejarLectura(pedido("image/jpeg", 10, null), d)).status).toBe(400);
    expect((await manejarLectura(pedido("image/jpeg", 10, "no-es-un-uuid"), d)).status).toBe(400);
    expect(empezar).not.toHaveBeenCalled();
  });
  it("rechaza un PDF falso y un cuerpo sin tamaño", async () => {
    const { d, empezar } = armar();
    const f = new FormData();
    f.append("local", LOCAL);
    f.append("archivo", new File([new Uint8Array(10)], "f", { type: "application/pdf" }));
    const falso = new Request("https://x.test", {
      method: "POST",
      body: f,
      headers: { "content-length": "500" },
    });
    expect((await manejarLectura(falso, d)).status).toBe(400);
    const sin = new Request("https://x.test", { method: "POST", body: f.get("local") as string });
    expect((await manejarLectura(sin, d)).status).toBe(413);
    expect(empezar).not.toHaveBeenCalled();
  });
  it("si la IA falla, cierra con un código fijo y no filtra nada", async () => {
    const { d, cerrar } = armar({
      leer: async () => {
        throw new Error("clave-secreta Harina 000");
      },
    });
    const r = await manejarLectura(pedido(), d);
    expect(r.status).toBe(502);
    expect(await r.text()).not.toContain("clave-secreta");
    expect(cerrar.mock.calls[0]![0]).toMatchObject({
      estado: "error",
      error: "model_error",
      propuesta: null,
    });
  });
  it.each([
    [401, /clave de la IA/],
    [402, /no tiene saldo/],
    [429, /límite/],
    [529, /caído/],
    [undefined, /conectarnos/],
  ])("si la API contesta %s, dice qué pasó", async (status, texto) => {
    const { d } = armar({
      leer: async () => {
        throw new ErrorLectura("model_error", "x", status);
      },
    });
    const r = await manejarLectura(pedido(), d);
    expect(((await r.json()) as { error: string }).error).toMatch(texto);
  });
  it("si no era una factura, cierra con error y avisa en palabras", async () => {
    const { d, cerrar } = armar({
      leer: async () => ({
        texto: JSON.stringify({ ...base, es_comprobante: false, motivo: "es un remito" }),
        uso: { modelo: "m", entrada: 1, salida: 1, usd: 0.1 },
      }),
    });
    const r = await manejarLectura(pedido(), d);
    expect(r.status).toBe(422);
    expect(cerrar.mock.calls[0]![0]).toMatchObject({
      estado: "error",
      error: "not_a_comprobante",
      usd: 0.1,
    });
  });
});
