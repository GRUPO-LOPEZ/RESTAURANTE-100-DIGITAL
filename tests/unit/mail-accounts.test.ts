import { describe, expect, it } from "vitest";

import { safeError } from "@/supabase/functions/_shared/guard";
import {
  type MailAccount,
  accountSecrets,
  groupByAccount,
  isPrivateAddress,
  mailErrorLabel,
  serverProblem,
  transportOptions,
} from "@/supabase/functions/_shared/mail";

const gmail: MailAccount = {
  id: "a",
  from_address: "compras@ejemplo.test",
  smtp_host: "smtp.gmail.com",
  smtp_port: 465,
  username: "compras@ejemplo.test",
  password: "clave",
};

describe("con qué cuenta sale cada mensaje", () => {
  it("junta los mensajes por cuenta y deja aparte los que no tienen", () => {
    const { byAccount, withoutAccount } = groupByAccount(
      [{ id: "1" }, { id: "2" }, { id: "3" }, { id: "4" }],
      [
        { message_id: "1", mail_account_id: "a" },
        { message_id: "2", mail_account_id: "b" },
        { message_id: "3", mail_account_id: "a" },
        { message_id: "4", mail_account_id: null },
      ],
    );
    expect([...byAccount.entries()].map(([k, v]) => [k, v.map((m) => m.id)])).toEqual([
      ["a", ["1", "3"]],
      ["b", ["2"]],
    ]);
    expect(withoutAccount.map((m) => m.id)).toEqual(["4"]);
  });

  it("un mensaje que la base no devolvió tampoco sale", () => {
    expect(groupByAccount([{ id: "9" }], []).withoutAccount).toHaveLength(1);
  });
});

describe("cómo se conecta", () => {
  it("Gmail en el 465 va con TLS directo", () => {
    const o = transportOptions(gmail, false);
    expect(o.secure).toBe(true);
    expect(o.requireTLS).toBe(true);
    expect(o.auth).toEqual({ user: "compras@ejemplo.test", pass: "clave" });
  });

  it("fuera de local, en el 587 se exige STARTTLS (la contraseña no viaja sin cifrar)", () => {
    const o = transportOptions({ ...gmail, smtp_port: 587 }, false);
    expect(o.secure).toBe(false);
    expect(o.requireTLS).toBe(true);
    expect(o.ignoreTLS).toBe(false);
  });

  it("Mailpit local, sin cuenta, va sin TLS", () => {
    const o = transportOptions(
      { ...gmail, smtp_host: "inbucket", smtp_port: 1025, username: "" },
      true,
    );
    expect(o.auth).toBeUndefined();
    expect(o.ignoreTLS).toBe(true);
  });
});

describe("el motivo que se guarda", () => {
  it("es un texto fijo en español, sin la respuesta del servidor", () => {
    const auth = Object.assign(new Error("535-5.7.8 Username and Password not accepted"), {
      code: "EAUTH",
    });
    expect(mailErrorLabel(auth)).toBe(
      "El correo no aceptó el usuario o la contraseña de aplicación.",
    );
    expect(mailErrorLabel(new Error("connect ECONNREFUSED 10.0.0.5:25"))).toBe(
      "El servidor de correo no responde.",
    );
    expect(mailErrorLabel(new Error("getaddrinfo ENOTFOUND smtp.gmial.com"))).toBe(
      "No existe ese servidor de correo: revisá el nombre.",
    );
    expect(mailErrorLabel(new Error("algo raro 10.0.0.5"))).toBe("No se pudo usar el correo.");
  });

  it("el registro oculta también el AUTH PLAIN en base64", () => {
    const plain = btoa("\0compras@ejemplo.test\0clave");
    const text = safeError(new Error(`AUTH PLAIN ${plain} rechazado`), accountSecrets(gmail));
    expect(text).not.toContain(plain);
    expect(text).toContain("[oculto]");
  });
});

describe("nunca a la red interna", () => {
  it("reconoce las direcciones internas", () => {
    for (const ip of [
      "127.0.0.1",
      "10.1.2.3",
      "172.20.0.4",
      "192.168.1.1",
      "169.254.169.254",
      "100.64.0.1",
      "::1",
      "fd00::1",
      "fe80::1",
      "::ffff:10.0.0.1",
    ])
      expect(isPrivateAddress(ip), ip).toBe(true);
    for (const ip of ["142.250.0.109", "8.8.8.8", "2a00:1450::6d"])
      expect(isPrivateAddress(ip), ip).toBe(false);
  });

  it("fuera de local no se conecta a un servidor interno ni a uno que no existe", async () => {
    const dns = (table: Record<string, string[]>) => async (h: string, t: "A" | "AAAA") =>
      t === "A" ? (table[h] ?? []) : [];
    expect(
      await serverProblem("smtp.gmail.com", false, dns({ "smtp.gmail.com": ["142.250.0.109"] })),
    ).toBeNull();
    expect(
      await serverProblem(
        "interno.ejemplo.test",
        false,
        dns({ "interno.ejemplo.test": ["10.0.0.5"] }),
      ),
    ).toMatch(/dirección interna/);
    expect(await serverProblem("smtp.gmial.com", false, dns({}))).toMatch(/No existe/);
    // En la máquina local se usa Mailpit (inbucket), que es interno.
    expect(await serverProblem("inbucket", true, dns({}))).toBeNull();
  });
});
