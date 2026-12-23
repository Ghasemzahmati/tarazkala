-- TarazKala product point rules and automatic points on recorded sales.
alter table public.products
  add column if not exists points_per_unit bigint not null default 0
  check (points_per_unit >= 0);

create or replace function public.tarazkala_award_sale_points()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_points_per_unit bigint;
begin
  if new.product_id is null then
    return new;
  end if;

  select p.points_per_unit
    into v_points_per_unit
    from public.products p
   where p.id = new.product_id;

  if coalesce(v_points_per_unit, 0) > 0 then
    insert into public.points_ledger
      (customer_id, sale_id, points, description, created_by)
    values
      (new.customer_id, new.id, new.quantity * v_points_per_unit,
       'امتیاز خرید ' || new.product_title || ' (' || new.quantity || ' عدد)',
       new.created_by);
  end if;

  return new;
end;
$$;

drop trigger if exists sales_award_product_points on public.sales;
create trigger sales_award_product_points
after insert on public.sales
for each row execute function public.tarazkala_award_sale_points();
