import { describe, expect, it } from "vitest";

import {
  dueText,
  paperTime,
  readingState,
  temperatureParameter,
  type TabletThreshold,
} from "@/lib/kitchen-tablet";

const ZONE = "America/Argentina/Buenos_Aires";
const thresholds: TabletThreshold[] = [
  { parameter: "fridge", direction: "max", limit_value: 5, warn_value: 4 },
  { parameter: "poultry_core", direction: "min", limit_value: 74, warn_value: null },
];

describe("temperatureParameter", () => {
  it("en cocción manda el alimento; sin mínimo, nulo", () => {
    expect(temperatureParameter("cooking", "poultry")).toBe("poultry_core");
    expect(temperatureParameter("cooking", "vegetable")).toBeNull();
    expect(temperatureParameter("fridge")).toBe("fridge");
  });
});

describe("readingState", () => {
  it("marca fuera de rango según el sentido del límite", () => {
    expect(readingState(thresholds, "fridge", 7).status).toBe("bad");
    expect(readingState(thresholds, "fridge", 4.5).status).toBe("warn");
    expect(readingState(thresholds, "poultry_core", 70).status).toBe("bad");
    expect(readingState(thresholds, "poultry_core", 74).status).toBe("ok");
  });

  it("sin parámetro no hay verde", () => {
    expect(readingState(thresholds, null, 10).status).toBe("none");
  });
});

describe("paperTime", () => {
  // 15:00 en Buenos Aires.
  const now = new Date("2027-01-02T18:00:00Z");

  it("toma la hora del local", () => {
    expect(paperTime("14:30", ZONE, now)).toBe("2027-01-02T17:30:00.000Z");
    expect(paperTime("1430", ZONE, now)).toBe("2027-01-02T17:30:00.000Z");
  });

  it("una hora que todavía no llegó es de ayer", () => {
    expect(paperTime("23:00", ZONE, now)).toBe("2027-01-02T02:00:00.000Z");
  });

  it("rechaza lo que no es una hora", () => {
    expect(paperTime("25:00", ZONE, now)).toBeNull();
    expect(paperTime("tarde", ZONE, now)).toBeNull();
  });
});

describe("dueText", () => {
  const now = new Date("2027-01-02T18:00:00Z");

  it("cuenta lo que falta y lo que se pasó", () => {
    expect(dueText("2027-01-02T18:38:00Z", now)).toEqual({ text: "En 38 min", late: false });
    expect(dueText("2027-01-02T19:10:00Z", now).text).toBe("En 1 h 10 min");
    expect(dueText("2027-01-02T17:55:00Z", now)).toEqual({ text: "Pasó hace 5 min", late: true });
  });
});
