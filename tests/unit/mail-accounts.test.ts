import { describe, expect, it } from "vitest";

import {
  type MailAccount,
  groupByAccount,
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
