import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

export async function getWorkspace() {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) redirect("/login");
  const { data: membership } = await supabase.from("memberships").select("organization_id, role, organizations(name)").eq("user_id", user.id).order("created_at").limit(1).maybeSingle();
  return { supabase, user, membership, organizationId: membership?.organization_id ?? null, organizationName: (membership?.organizations as unknown as { name: string } | null)?.name ?? "Set up your workspace" };
}
