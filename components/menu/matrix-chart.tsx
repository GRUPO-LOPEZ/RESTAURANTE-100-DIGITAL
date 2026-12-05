"use client";

import {
  CartesianGrid,
  LabelList,
  ReferenceArea,
  ReferenceLine,
  ResponsiveContainer,
  Scatter,
  ScatterChart,
  Tooltip,
  XAxis,
  YAxis,
  ZAxis,
} from "recharts";

import { formatMoney } from "@/lib/money";
import {
  QUADRANTS,
  QUADRANT_ORDER,
  quadrantLabel,
  type MatrixPoint,
  type Quadrant,
} from "@/lib/matrix";

// La matriz de Kasavana y Smith (ADR-0080): participación (eje horizontal) contra contribución por plato (vertical),
// con la burbuja del tamaño de la contribución total, las dos líneas de corte y los 4 cuadrantes con su nombre. Los
// puntos van en los tonos fuertes (3:1 sobre el fondo, ADR-0015), una serie por cuadrante (4, el máximo) y cada uno con
// su forma: el color nunca es la única señal. La misma información está en una tabla para lectores de pantalla.

const COLORS: Record<Quadrant, string> = {
  star: "var(--color-chart-strong-2)",
  plowhorse: "var(--color-chart-strong-1)",
  puzzle: "var(--color-chart-strong-4)",
  dog: "var(--color-chart-strong-3)",
};
const SHAPES: Record<Quadrant, "circle" | "square" | "diamond" | "triangle"> = {
  star: "circle",
  plowhorse: "square",
  puzzle: "diamond",
  dog: "triangle",
};
const tick = { fill: "var(--color-ink-muted)", fontSize: 12 };
const pct = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 1 });
const thousands = new Intl.NumberFormat("es-AR", { maximumFractionDigits: 1 });
// «$ 9,7 mil» (no «K»).
const axisMoney = (v: number) =>
  Math.abs(v) >= 1000 ? `$ ${thousands.format(v / 1000)} mil` : `$ ${thousands.format(v)}`;

// Para que los nombres no se pisen: si un punto tiene otro cerca (en la escala del gráfico) que ya puso su nombre
// arriba, el suyo va abajo.
function withLabelSide(points: MatrixPoint[], spanX: number, spanY: number) {
  const placed: { x: number; y: number; below: boolean }[] = [];
  return [...points]
    .sort((a, b) => b.y - a.y)
    .map((p) => {
      const near = placed.filter(
        (q) => Math.abs(q.x - p.x) / spanX < 0.18 && Math.abs(q.y - p.y) / spanY < 0.07,
      );
      const below = near.some((q) => !q.below);
      placed.push({ x: p.x, y: p.y, below });
      return { ...p, labelTop: below ? "" : p.name, labelBottom: below ? p.name : "" };
    });
}

export function MatrixChart({
  points,
  popularityCut,
  marginCut,
}: {
  points: MatrixPoint[];
  // En porcentaje (7 = 7 %) y en pesos.
  popularityCut: number;
  marginCut: number;
}) {
  const maxX = Math.max(popularityCut * 2, ...points.map((p) => p.x)) * 1.1;
  const ys = points.map((p) => p.y);
  const span = Math.max(Math.max(...ys, marginCut) - Math.min(...ys, marginCut), 1);
  const minY = Math.floor((Math.min(...ys, marginCut) - span * 0.15) / 100) * 100;
  const maxY = Math.ceil((Math.max(...ys, marginCut) + span * 0.15) / 100) * 100;
  const data = withLabelSide(points, maxX, maxY - minY);
  return (
    <figure className="relative flex min-h-0 flex-1 flex-col gap-2">
      <figcaption className="flex flex-wrap gap-x-4 gap-y-1 text-sm text-ink">
        {QUADRANT_ORDER.map((q) => (
          <span key={q} className="inline-flex items-center gap-1">
            <Shape quadrant={q} />
            {QUADRANTS[q].label}
          </span>
        ))}
        <span className="text-ink-muted">· el tamaño es la contribución total</span>
      </figcaption>
      <div className="relative h-72 desk:h-auto desk:min-h-40 desk:flex-1" aria-hidden="true">
        <div className="absolute inset-0">
          <ResponsiveContainer width="100%" height="100%">
            <ScatterChart
              accessibilityLayer={false}
              margin={{ top: 8, right: 16, bottom: 16, left: 24 }}
            >
              <CartesianGrid stroke="var(--color-line)" />
              {/* Los cuadrantes, con su nombre en la esquina de afuera. */}
              <ReferenceArea
                x1={popularityCut}
                x2={maxX}
                y1={marginCut}
                y2={maxY}
                fill="none"
                label={{
                  value: QUADRANTS.star.label,
                  position: "insideTopRight",
                  fill: "var(--color-ink)",
                  fontSize: 12,
                }}
              />
              <ReferenceArea
                x1={popularityCut}
                x2={maxX}
                y1={minY}
                y2={marginCut}
                fill="none"
                label={{
                  value: QUADRANTS.plowhorse.label,
                  position: "insideBottomRight",
                  fill: "var(--color-ink)",
                  fontSize: 12,
                }}
              />
              <ReferenceArea
                x1={0}
                x2={popularityCut}
                y1={marginCut}
                y2={maxY}
                fill="none"
                label={{
                  value: QUADRANTS.puzzle.label,
                  position: "insideTopLeft",
                  fill: "var(--color-ink)",
                  fontSize: 12,
                }}
              />
              <ReferenceArea
                x1={0}
                x2={popularityCut}
                y1={minY}
                y2={marginCut}
                fill="none"
                label={{
                  value: QUADRANTS.dog.label,
                  position: "insideBottomLeft",
                  fill: "var(--color-ink)",
                  fontSize: 12,
                }}
              />
              <ReferenceLine
                x={popularityCut}
                stroke="var(--color-ink-muted)"
                strokeDasharray="6 3"
              />
              <ReferenceLine y={marginCut} stroke="var(--color-ink-muted)" strokeDasharray="6 3" />
              <XAxis
                type="number"
                dataKey="x"
                domain={[0, maxX]}
                tick={tick}
                tickFormatter={(v: number) => `${pct.format(v)} %`}
                label={{
                  value: "Participación en las ventas del rubro",
                  position: "insideBottom",
                  offset: -8,
                  fill: "var(--color-ink-muted)",
                  fontSize: 12,
                }}
              />
              <YAxis
                type="number"
                dataKey="y"
                domain={[minY, maxY]}
                tick={tick}
                width={64}
                tickFormatter={axisMoney}
                label={{
                  value: "Contribución por plato",
                  angle: -90,
                  position: "insideLeft",
                  offset: -16,
                  fill: "var(--color-ink-muted)",
                  fontSize: 12,
                  style: { textAnchor: "middle" },
                }}
              />
              <ZAxis type="number" dataKey="z" range={[60, 600]} />
              <Tooltip
                cursor={false}
                contentStyle={{
                  background: "var(--color-surface)",
                  border: "1px solid var(--color-line)",
                  borderRadius: 8,
                  color: "var(--color-ink)",
                  fontSize: 14,
                }}
                formatter={(value, name) =>
                  name === "x"
                    ? [`${pct.format(Number(value))} %`, "Participación"]
                    : name === "y"
                      ? [formatMoney(Number(value)), "Contribución por plato"]
                      : [formatMoney(Number(value)), "Contribución total"]
                }
              />
              {QUADRANT_ORDER.map((q) => (
                <Scatter
                  key={q}
                  name={QUADRANTS[q].label}
                  data={data.filter((p) => p.quadrant === q)}
                  fill={COLORS[q]}
                  shape={SHAPES[q]}
                  isAnimationActive={false}
                >
                  <LabelList dataKey="labelTop" content={TopLabel} />
                  <LabelList dataKey="labelBottom" content={BottomLabel} />
                </Scatter>
              ))}
            </ScatterChart>
          </ResponsiveContainer>
        </div>
      </div>
      {/* Una tabla no respeta el ancho de 1 px de sr-only: va adentro de un div oculto (si no, agranda la página). */}
      <div className="sr-only">
        <table>
          <caption>Los platos de la matriz</caption>
          <thead>
            <tr>
              <th scope="col">Plato</th>
              <th scope="col">Cuadrante</th>
              <th scope="col">Participación</th>
              <th scope="col">Contribución por plato</th>
              <th scope="col">Contribución total</th>
              <th scope="col">Cambio contra el mes anterior</th>
            </tr>
          </thead>
          <tbody>
            {points.map((p) => (
              <tr key={p.id}>
                <th scope="row">{p.name}</th>
                <td>{quadrantLabel(p.quadrant, p.strategic)}</td>
                <td>{`${pct.format(p.x)} %`}</td>
                <td>{formatMoney(p.y)}</td>
                <td>{formatMoney(p.z)}</td>
                <td>{p.moved ?? "Sin cambio"}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </figure>
  );
}

function Shape({ quadrant }: { quadrant: Quadrant }) {
  const fill = COLORS[quadrant];
  return (
    <svg aria-hidden="true" viewBox="0 0 12 12" className="size-3">
      {SHAPES[quadrant] === "circle" ? <circle cx="6" cy="6" r="5" fill={fill} /> : null}
      {SHAPES[quadrant] === "square" ? (
        <rect x="1" y="1" width="10" height="10" fill={fill} />
      ) : null}
      {SHAPES[quadrant] === "diamond" ? <path d="M6 0.5 11.5 6 6 11.5 0.5 6Z" fill={fill} /> : null}
      {SHAPES[quadrant] === "triangle" ? <path d="M6 1 11 11H1Z" fill={fill} /> : null}
    </svg>
  );
}

// El nombre del plato, entero y en un renglón (Recharts lo partiría palabra por palabra), arriba o abajo del punto,
// según su tamaño (x, y, width y height son los de la burbuja).
type LabelProps = {
  x?: number | string;
  y?: number | string;
  width?: number | string;
  height?: number | string;
  value?: unknown;
};
function PointLabel({ props, below }: { props: LabelProps; below: boolean }) {
  const text = String(props.value ?? "");
  if (!text) return null;
  const x = Number(props.x ?? 0) + Number(props.width ?? 0) / 2;
  const y = below
    ? Number(props.y ?? 0) + Number(props.height ?? 0) + 14
    : Number(props.y ?? 0) - 5;
  return (
    <text x={x} y={y} textAnchor="middle" fill="var(--color-ink)" fontSize={12}>
      {text}
    </text>
  );
}
function TopLabel(props: LabelProps) {
  return <PointLabel props={props} below={false} />;
}
function BottomLabel(props: LabelProps) {
  return <PointLabel props={props} below />;
}
