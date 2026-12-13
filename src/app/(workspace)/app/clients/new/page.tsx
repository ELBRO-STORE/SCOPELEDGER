import Link from "next/link";
import { createClientAction } from "../actions";
import { ClientForm } from "@/components/client-form";
export default async function NewClientPage({ searchParams }: { searchParams: Promise<{ error?: string }> }) { const { error } = await searchParams; return <div className="content" style={{ maxWidth: 760 }}><div className="eyebrow">Relationships</div><h1 className="page-title">Add a client</h1><p className="muted">Keep contact details alongside all their project history.</p><section className="card" style={{ padding: 24, marginTop: 24 }}>{error && <p role="alert" style={{ color: "#a13b32", fontSize: 13 }}>{error}</p>}<ClientForm/></section></div>; }
