import "server-only";
import { createHash } from "node:crypto";
import { createClient as createSupabaseClient } from "@supabase/supabase-js";

export async function activateLifetimeLicense(code:string,organizationId:string){const url=process.env.NEXT_PUBLIC_SUPABASE_URL;const serviceKey=process.env.SUPABASE_SERVICE_ROLE_KEY;if(!url||!serviceKey)return {ok:false as const,reason:"License administration is not configured."};const normalized=code.trim();if(normalized.length<32||normalized.length>160)return {ok:false as const,reason:"License code is invalid."};const hash=createHash("sha256").update(normalized).digest("hex");const admin=createSupabaseClient(url,serviceKey,{auth:{autoRefreshToken:false,persistSession:false}});const {data,error}=await admin.rpc("activate_lifetime_license",{license_hash:hash,target_organization:organizationId});if(error||data!==true)return {ok:false as const,reason:"License code is invalid, expired, revoked or already assigned."};return {ok:true as const};}
