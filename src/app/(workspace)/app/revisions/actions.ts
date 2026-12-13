"use server";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { getWorkspace } from "@/lib/workspace";
export async function logRevisionAction(form:FormData){const parsed=z.object({projectId:z.uuid(),description:z.string().trim().min(1).max(1000),quantity:z.coerce.number().int().min(1).max(100)}).safeParse({projectId:form.get("project_id"),description:form.get("description"),quantity:form.get("quantity")});if(!parsed.success)redirect("/app/revisions?error=Check+revision+details");const {supabase,organizationId}=await getWorkspace();const {data:p}=await supabase.from("projects").select("id").eq("id",parsed.data.projectId).eq("organization_id",organizationId??"").maybeSingle();if(!p)redirect("/app/revisions?error=Project+not+found");const {error}=await supabase.rpc("log_project_revision",{target_project:parsed.data.projectId,revision_description:parsed.data.description,units:parsed.data.quantity});if(error)redirect("/app/revisions?error=Unable+to+record+revision");revalidatePath("/app/revisions");redirect("/app/revisions?message=Revision+recorded");}
