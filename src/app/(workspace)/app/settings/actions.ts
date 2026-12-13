"use server";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { activateLifetimeLicense } from "@/lib/licensing";
import { getWorkspace } from "@/lib/workspace";
export async function redeemLicenseAction(form:FormData){const code=z.string().trim().min(32).max(160).safeParse(form.get("license_code"));if(!code.success)redirect("/app/settings?license_error=Enter+a+valid+license+code");const {membership,organizationId,user}=await getWorkspace();if(!organizationId||membership?.role!=="owner")redirect("/app/settings?license_error=Only+workspace+owners+can+apply+a+license");const result=await activateLifetimeLicense(code.data,organizationId);if(!result.ok)redirect(`/app/settings?license_error=${encodeURIComponent(result.reason)}`);revalidatePath("/app/settings");redirect("/app/settings?license_success=Lifetime+license+activated");}
