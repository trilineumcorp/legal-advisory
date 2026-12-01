"use server";

import { adminSend } from "@/lib/api/admin";
import { requirePermission } from "@/lib/auth/dal";
import { badId, field, isUuid, settle, type ActionState } from "@/lib/console/action";

function body(form: FormData) {
  const sort = Number.parseInt(field(form, "sort_order") || "0", 10);
  const parent = field(form, "parent_id");
  return {
    name: field(form, "name"),
    description: field(form, "description") || null,
    sort_order: Number.isFinite(sort) ? sort : 0,
    parent_id: isUuid(parent) ? parent : null,
  };
}

export async function createCategory(_: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("catalog.manage");
  const b = body(form);
  return settle(
    await adminSend("POST", "/api/v1/admin/categories", {
      ...b,
      description: b.description ?? undefined,
      parent_id: b.parent_id ?? undefined,
    }),
    "Category created.",
  );
}

export async function updateCategory(id: string, _: ActionState, form: FormData): Promise<ActionState> {
  await requirePermission("catalog.manage");
  if (!isUuid(id)) return badId;
  const b = body(form);
  return settle(
    await adminSend("PATCH", `/api/v1/admin/categories/${id}`, {
      name: b.name,
      description: b.description,
      sort_order: b.sort_order,
    }),
    "Category updated.",
  );
}

export async function setCategoryActive(id: string, active: boolean, _: ActionState): Promise<ActionState> {
  await requirePermission("catalog.manage");
  if (!isUuid(id)) return badId;
  return settle(
    await adminSend("POST", `/api/v1/admin/categories/${id}/${active ? "activate" : "deactivate"}`),
    active ? "Category activated." : "Category deactivated.",
  );
}
