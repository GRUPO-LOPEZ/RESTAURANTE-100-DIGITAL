// El worker de pdfjs-dist no trae tipos. El lector de listas solo lo carga y lo deja en globalThis.pdfjsWorker para que
// pdfjs lo use (lib/imports/price-list-file.ts).
declare module "pdfjs-dist/legacy/build/pdf.worker.mjs" {
  export const WorkerMessageHandler: unknown;
}
