-- C7 (revisión de staging de Soy, 2/12): la razón social del proveedor se guarda en mayúsculas, como figura en la
-- factura y en ARCA («alimentos creativos srl» → «ALIMENTOS CREATIVOS SRL»). El nombre de fantasía queda como se
-- escribe. Un solo lugar decide (un trigger), así vale para el alta, la ficha, el alta rápida, la importación y el alta
-- desde la factura. Decisión de Joaco, 2026-12-12.

create function catalog.supplier_legal_name_upper()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.name := upper(btrim(new.name));
  return new;
end
$$;
comment on function catalog.supplier_legal_name_upper() is
  'Interna (trigger): pasa la razón social del proveedor a mayúsculas y sin espacios en los bordes, como en la factura.';
revoke execute on function catalog.supplier_legal_name_upper() from public;

create trigger supplier_legal_name_upper before insert or update of name on catalog.suppliers
  for each row execute function catalog.supplier_legal_name_upper();

-- Los ya cargados, también los dados de baja: el índice único compara en minúsculas (suppliers_name_key), así que pasarlos a mayúsculas no choca.
select core.set_change_context('C7: razón social en mayúsculas, como en la factura', 'maintenance');
update catalog.suppliers set name = name
 where name is distinct from upper(btrim(name));
