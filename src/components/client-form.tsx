"use client";
import { useTransition } from "react";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { useRouter } from "next/navigation";
import { clientSchema } from "@/lib/schemas";
import { createClientAction } from "@/(workspace)/app/clients/actions";
import type { z } from "zod";
type Values=z.infer<typeof clientSchema>;
export function ClientForm(){const router=useRouter();const [pending,startTransition]=useTransition();const {register,handleSubmit,formState:{errors}}=useForm<Values>({resolver:zodResolver(clientSchema),defaultValues:{name:"",email:"",company:"",phone:""}});const submit=handleSubmit(values=>{const form=new FormData();Object.entries(values).forEach(([key,value])=>form.set(key,value??""));startTransition(async()=>{await createClientAction(form);router.refresh();});});return <form onSubmit={submit} noValidate><div className="field"><label htmlFor="name">Client name *</label><input id="name" maxLength={120} {...register("name")}/>{errors.name&&<span role="alert" style={{color:"#a13b32",fontSize:11}}>{errors.name.message}</span>}</div><div className="field"><label htmlFor="company">Company</label><input id="company" maxLength={120} {...register("company")}/></div><div className="field"><label htmlFor="email">Email</label><input id="email" type="email" {...register("email")}/>{errors.email&&<span role="alert" style={{color:"#a13b32",fontSize:11}}>{errors.email.message}</span>}</div><div className="field"><label htmlFor="phone">Phone</label><input id="phone" type="tel" maxLength={40} {...register("phone")}/></div><div style={{display:"flex",gap:10,marginTop:24}}><button className="btn" disabled={pending}>{pending?"Saving…":"Save client"}</button><button type="button" className="btn btn-secondary" onClick={()=>router.push("/app/clients")}>Cancel</button></div></form>;}
